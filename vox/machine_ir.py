"""Resolve machine expressions once for the AnTT model and proof search.

The constructors below are strict except for choose. Let bindings
remain explicit even when the continuation never reads the binder.
"""
from dataclasses import dataclass

from diagnostics import Issue
from lower import indexed
import machine_pool
import machine_records
from machine_types import BOOL, INT, array, instance, option, value


@dataclass(frozen=True)
class Expr:
    op: str
    source: dict
    args: tuple = ()
    atom: object = None
    types: tuple = ()
    callee: tuple | None = None
    guard: tuple | None = None

    @property
    def requires(self):
        return self.guard[0]["name"] if self.guard else None

    @property
    def imported(self):
        return self.source["op"] == "import"


def slot(p):
    return indexed("x", p["slot"]) if p["op"] == "bind" else "_"


BINARY = ("add", "sub", "wrapAdd", "wrapSub")


def scale(x, zero, factor, step):
    """Consume the literal from the high end, sharing each signed prefix.

    The caller binds the operand even at zero. A negative factor
    starts at -x so every partial result lies between zero and the
    final product. Neither the model nor the proof recurses per bit.
    """
    if factor == 0:
        return zero
    unit = step("minus", zero, x) if factor < 0 else x
    value = unit
    for bit in bin(abs(factor))[3:]:
        value = step("plus", value, value)
        if bit == "1":
            value = step("plus", value, unit)
    return value


def visit(expr):
    yield expr
    for child in expr.args:
        yield from visit(child)


def direct(d):
    """The typed tree represents a final function pattern as an implicit match."""
    if "cases" not in d:
        return d
    # All slots in a compiler capture are integers.
    field = dict(slot="arg", type=d["inputs"][-1], span=d["span"])
    param = dict(op="bind", name="arg", **field)
    body = dict(op="match", subject=dict(op="var", **field), span=d["span"],
                cases=d["cases"], type=d["output"])
    return dict(d, params=[*d["params"], param], body=body)


class Reader:
    def __init__(self, file, target, provider=None):
        self.target = target
        self.provider = provider
        self.linear = set()
        self.literals = set()
        self.file = file
        self.functions = {}
        self.wraps = []
        self.sites = []

    def error(self, e, reason):
        raise Issue(self.file, e["span"], "V201", "unsupported", reason)

    def function(self, d):
        if d["kind"] != "function" or d["recursive"] or "body" not in d:
            self.error(d, "expected a nonrecursive machine function with a direct body")
        scope = {}
        self.records = d.get("layouts", {})
        mapping = d.get("mapping")
        for p in d["params"]:
            self.bind(p, scope, data_buffer=mapping is not None)
        task = d["body"]["op"] == "init"
        if task and not array(d["output"]):
            self.error(d, "expected an immutable parallel result")
        result = d["output"][2] if task else d["output"]
        if not mapping and not (value(result) or machine_records.get(self.records, result)):
            self.error(d, "return a scalar or an option containing a scalar")
        if d["check"] and result != BOOL:
            raise Issue(d.get("check_file", self.file), d["check"], "V201", "unsupported",
                        "[@@vox.check] requires a Boolean property")
        body = self.init(d["body"], scope, mapping) if task else self.read(d["body"], scope)
        # Compute this per function. Unrelated later definitions
        # must leave the goal of a handwritten proof unchanged.
        for node in visit(body):
            if (node.op in BINARY or node.op == "scale" or (node.op == "int" and abs(node.atom) > 1)
                    or (node.op == "call" and self.linear_call(node))):
                self.linear.add(d["name"])
                break
        if any(d.get(key, {}).get("name") in self.linear for key in ("requires", "ensures")):
            self.linear.add(d["name"])
        return body

    def linear_call(self, e):
        if e.imported:
            return e.atom in self.provider.linear
        return e.atom in self.linear

    def init(self, e, scope, mapping):
        size = self.read(e["length"], scope)
        if size.op != "size" or size.args[0].op != "var":
            self.error(e["length"], "expected the length of an immutable array parameter")
        if not machine_pool.configured(e):
            for name in ("jobs", "grain"):
                if type(e[name]) is not int or e[name] <= 0:
                    self.error(e, f"expected a positive constant for ~{name}")
        inner = scope.copy()
        self.bind(e["index"], inner)
        if e["index"]["type"] != INT:
            self.error(e["index"], "expected an integer callback position")
        if mapping:
            # data_map.resolve checked the source index, array identity,
            # operation UID and every argument before admitting this call.
            e = dict(e, mapping=mapping)
            callback = Expr("mapped", e["body"], (size.args[0],), mapping)
        else:
            callback = self.reply(e["body"], inner)
        self.sites.append(e)
        return Expr("init", e, (size.args[0], callback))

    def reply(self, e, scope):
        # A failure is a terminal outcome. Never turn an OCaml
        # exception into an ordinary value passed to a local call.
        if e["op"] == "invalid_arg":
            if any(type(b) is not int or not 0 <= b <= 255 for b in e["bytes"]):
                self.error(e, "invalid byte in exception literal")
            return Expr("failure", e, atom=tuple(e["bytes"]))
        if e["op"] == "if":
            b, t, f = e["args"]
            return Expr("choose", e, (self.read(b, scope), self.reply(t, scope), self.reply(f, scope)))
        if e["op"] == "let":
            return self.local(e, scope, self.reply)
        if e["op"] == "match":
            return self.match(e, scope, self.reply)
        return Expr("success", e, (self.read(e, scope),))

    def local(self, e, scope, follow):
        value = self.read(e["value"], scope)
        inner = scope.copy()
        p = e["pattern"]
        self.bind(p, inner)
        return Expr("bind", e, (value, follow(e["body"], inner)), p.get("slot"))

    def bind(self, p, scope, *, data_buffer=False):
        if p["op"] not in ("bind", "any"):
            self.error(p, "expected a variable or wildcard")
        ty = p["type"]
        element = ty[2] if array(ty) else ty
        if not (data_buffer and array(ty) or machine_records.get(self.records, element) or value(element)):
            self.error(p, "expected a checked value or an immutable array of checked values")
        if p["op"] == "bind":
            scope[p["slot"]] = ty

    def match(self, e, scope, follow):
        if not option(e["subject"]["type"]) or not value(e["subject"]["type"]):
            self.error(e, "expected an option of a scalar in this match")
        arg = self.read(e["subject"], scope)
        choices = {}
        for case in e["cases"]:
            pat = case["pattern"]
            if (pat["op"] != "construct" or pat["family"] != "option"
                    or pat["name"] in choices):
                self.error(pat, "use one None and one Some case")
            choices[pat["name"]] = case
        if set(choices) != {"None", "Some"}:
            self.error(e, "expected an exhaustive option match")
        payload, = choices["Some"]["pattern"]["args"]
        inner = scope.copy()
        self.bind(payload, inner)
        no = follow(choices["None"]["body"], scope)
        yes = follow(choices["Some"]["body"], inner)
        return Expr("match", e, (arg, no, yes), payload)

    def read(self, e, scope):
        op = e["op"]
        if op == "var":
            if scope.get(e["slot"]) != e["type"]:
                self.error(e, "unbound or polymorphic local variable")
            return Expr("var", e, atom=e["slot"])
        if op == "let":
            return self.local(e, scope, self.read)
        if op == "match":
            return self.match(e, scope, self.read)
        if op == "init":
            self.error(e, "return Parallel.init directly, without nesting or cancellation")
        if op == "invalid_arg":
            self.error(e, "invalid_arg is supported only as a callback outcome")
        if op == "record":
            record = machine_records.get(self.records, e["type"])
            items = machine_records.initializers(e, record, self.error)
            return Expr("record", e, tuple(self.read(a, scope) for a in items), record)
        if op == "field":
            record = machine_records.get(self.records, e["base"]["type"])
            if (not record or record["name"] != e["family"]
                    or machine_records.fields(record)[e["index"]] != e["type"]):
                self.error(e, "expected a typed field of a scalar record parameter")
            return Expr("field", e, (self.read(e["base"], scope),), e["index"])
        if op == "integer":
            n = e["value"]
            if type(n) is not int or not self.target["minimum"] <= n <= self.target["maximum"]:
                self.error(e, "integer literal outside the captured target")
            if abs(n) > 1:
                self.literals.add(n)
            return Expr("int", e, atom=n)
        if op in ("min_int", "max_int"):
            return Expr(op, e)
        if op == "construct" and e["family"] == "bool":
            return Expr("bool", e, atom=e["name"] == "true")
        if op == "construct" and e["family"] == "option":
            if not value(e["type"]):
                self.error(e, "an option must contain a scalar")
            return Expr("option", e, tuple(self.read(a, scope) for a in e["args"]))
        if op not in ("if", "primitive", "call", "import"):
            self.error(e, "expected a scalar expression, a local call or an immutable array read")
        args = tuple(self.read(a, scope) for a in e["args"])
        if op == "if":
            return Expr("choose", e, args)
        name = e["name"]
        if op in ("call", "import"):
            scope = self.functions
            if op == "import":
                if self.provider is None or name not in self.provider.functions:
                    self.error(e, "expected the checked provider for this call")
                scope = self.provider.functions
                if not scope[name][0].get("public", True):
                    self.error(e, "the imported operation is private")
            if name not in scope:
                self.error(e, "expected an earlier function")
            fn, _ = scope[name]
            types = instance(fn, [a["type"] for a in e["args"]], e["type"])
            if types is None or array(fn["output"]):
                self.error(e, "expected a full call with consistent scalar types")
            # Bind both targets now. Proof search can enter the
            # provider and its private helpers without changing scope
            # in the caller's continuation. Names may overlap.
            guard = scope[fn["requires"]["name"]] if "requires" in fn else None
            return Expr("call", e, args, name, types, scope[name], guard)
        if name == "*":
            x, y = args
            swapped = x.op == "int"
            if swapped:
                x, y = y, x
            if y.op != "int":
                self.error(e, "multiply by an integer literal on either side")
            return Expr("scale", e, (x,), (y.atom, swapped))
        if name == "~-":
            name, args = "-", (Expr("int", e, atom=0), args[0])
        if name in ("+", "-"):
            x, y = args
            if name == "+" and x.op == "int" and y.op != "int" and abs(x.atom) == 1:
                x, y = y, x
            if y.op == "int" and abs(y.atom) == 1:
                step = "inc" if (name == "+") == (y.atom == 1) else "dec"
                args = (x,)
            else:
                step = "add" if name == "+" else "sub"
            if "wrap" in e:
                operation = "neg" if e["name"] == "~-" else step
                self.wraps.append(dict(operation=operation, span=e["span"], attribute=e["wrap"]))
                step = "wrap" + step.title()
            return Expr(step, e, args)
        if name in ("Iarray.length", "Iarray.get"):
            return Expr("size" if name == "Iarray.length" else "read", e, args)
        yes, no = Expr("bool", e, atom=True), Expr("bool", e, atom=False)
        if name == "not":
            return Expr("choose", e, (args[0], no, yes))
        if name == "&&":
            return Expr("choose", e, (*args, no))
        if name == "||":
            return Expr("choose", e, (args[0], yes, args[1]))
        if e.get("family") == "bool" and name == "=":
            x, y = args
            return Expr("choose", e, (x, y, Expr("choose", e, (y, no, yes))))
        if e.get("family") == "int":
            if name in (">", ">="):
                args = args[::-1]
            if name in ("<", ">", "<=", ">="):
                return Expr("less" if len(name) == 1 else "atMost", e, args)
            if name in ("=", "<>"):
                equal = Expr("equal", e, args)
                return equal if name == "=" else Expr("choose", e, (equal, no, yes))
        self.error(e, "expected a signed comparison or Boolean connective")
