"""Resolve machine expressions once for the AnTT model and proof search.

A choice or match evaluates only the reached branch. Let bindings
remain explicit even when the continuation never reads the binder.
"""
from dataclasses import dataclass, field

from diagnostics import Issue
from lower import indexed
import machine_entry
import machine_pool
import machine_records
from machine_search import Search
from machine_types import BOOL, CONTRACT_KEYS, INT, array, instance, option, optional_array, value


@dataclass(frozen=True)
class Expr:
    op: str
    source: dict
    args: tuple = ()
    atom: object = None
    types: tuple = ()
    callee: tuple | None = None
    guard: tuple | None = None
    library: object = field(default=None, compare=False, repr=False)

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


class Reader:
    def __init__(self, file, target, provider=None, libraries=None):
        self.target = target
        self.provider = provider
        self.libraries = libraries or {}
        self.linear = set()
        self.literals = set()
        self.file = file
        self.functions = {}
        self.wraps = []
        self.sites = []
        self.checked_get = False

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
        if optional_array(d["output"]):
            entry = machine_entry.read(d, self.functions, self.error)
            if entry.worker["name"] in self.linear:
                self.linear.add(d["name"])
            return Expr("entry", d["body"], atom=entry)
        task = d["body"]["op"] in ("init", "tabulate")
        if mapping and any(key in d for key in CONTRACT_KEYS):
            self.error(d, "a pure data map already has its own pointwise result law")
        if task and not array(d["output"]):
            self.error(d, "expected an immutable parallel result")
        result = d["output"][2] if task else d["output"]
        if d["body"]["op"] == "search" and d["body"].get("operation") == "Iarray.find_opt":
            if not option(result) or not value(result[2]):
                self.error(d, "search for integers, Booleans or optional values of either")
        elif not mapping and not (value(result) or machine_records.get(self.records, result)):
            self.error(d, "return a scalar or an option containing a scalar")
        if d["check"] and d["body"]["op"] == "search":
            raise Issue(d.get("check_file", self.file), d["check"], "V201", "unsupported",
                        "a search may find no match. Name its criterion instead of requiring true")
        if d["check"] and result != BOOL:
            raise Issue(d.get("check_file", self.file), d["check"], "V201", "unsupported",
                        "[@@vox.check] requires a Boolean property")
        if task or d["body"]["op"] in ("fold", "search"):
            body = self.traversal(d["body"], scope, mapping)
        else:
            body = self.read(d["body"], scope)
        # Compute this per function. Unrelated later definitions
        # must leave the goal of a handwritten proof unchanged.
        for node in visit(body):
            if (node.op in BINARY or node.op == "scale" or (node.op == "int" and abs(node.atom) > 1)
                    or (node.op == "call" and self.linear_call(node))):
                self.linear.add(d["name"])
                break
        if any(d.get(key, {}).get("name") in self.linear for key in CONTRACT_KEYS):
            self.linear.add(d["name"])
        return body

    def linear_call(self, e):
        if e.library:
            return e.atom in e.library.linear
        if e.imported:
            return e.atom in self.provider.linear
        return e.atom in self.linear

    def traversal(self, e, scope, mapping):
        size = self.read(e["length"], scope)
        if size.op != "size" or size.args[0].op != "var":
            self.error(e["length"], "expected the length of an immutable array parameter")
        if "ranges" in e or e["op"] == "init":
            for name in machine_pool.SCHEDULE:
                arg = e[name]
                if isinstance(arg, dict) and "parameter" in arg:
                    continue
                if type(arg) is not int or arg <= 0:
                    self.error(e, f"expected a positive constant for ~{name}")
        inner = scope.copy()
        self.bind(e["index"], inner)
        if e["index"]["type"] != INT:
            self.error(e["index"], "expected an integer callback position")
        if e["op"] == "search":
            item = e["length"]["args"][0]["type"][2]
            try:
                expected = Search(e.get("operation")).output(item)
            except ValueError:
                self.error(e, "expected a standard search operation")
            if e["type"] != expected or e["index"]["op"] != "bind" or e["body"]["type"] != BOOL:
                self.error(e, "expected a Boolean test and the corresponding search result")
            return Expr("search", e, (size.args[0], self.read(e["body"], inner)))
        if e["op"] == "fold":
            if (e.get("operation") not in ("Iarray.fold_left", "for") or
                    (e["operation"] == "for") != ("cell" in e)):
                self.error(e, "expected a left fold or a private counter loop")
            self.bind(e["accumulator"], inner)
            if e["index"]["op"] != "bind" or e["accumulator"]["op"] != "bind":
                self.error(e, "expected a position and accumulator binding")
            if (e["type"] != INT or e["accumulator"]["type"] != INT or
                    e["seed"]["type"] != INT or e["body"]["type"] != INT):
                self.error(e, "expected an integer accumulator throughout the fold")
            return Expr("fold", e, (size.args[0], self.read(e["seed"], scope),
                                    self.read(e["body"], inner)))
        if e["op"] == "tabulate":
            if "storage" in e or e.get("operation") == "Array.set":
                if (e.get("operation") != "Array.set" or not e.get("storage", {}).get("writes")
                        or e["index"]["op"] != "bind" or "initial" not in e):
                    self.error(e, "expected a complete series of stores to a private array")
                # The proof quantifies over every initial value. Evaluation
                # of the filler must still be safe even when the loop is empty.
                fill = self.read(e["initial"], scope)
                if (fill.op not in ("var", "int", "min_int", "max_int", "bool")
                        or e["initial"]["type"] not in (INT, BOOL)
                        or e["initial"]["type"] != e["body"]["type"]):
                    self.error(e, "initialize the private array with a literal or an argument")
            if "ranges" in e:
                if "storage" not in e:
                    self.error(e, "expected a private output for the range worker")
                self.sites.append(e)
            return Expr("init", e, (size.args[0], self.read(e["body"], inner)))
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
        if e["op"] == "assert":
            return self.assertion(e, scope, self.reply)
        if e["op"] == "let":
            return self.local(e, scope, self.reply)
        if e["op"] == "match":
            return self.match(e, scope, self.reply)
        return Expr("success", e, (self.read(e, scope),))

    def assertion(self, e, scope, follow):
        test, body = e["args"]
        if test["type"] != BOOL:
            self.error(test, "expected a Boolean assertion")
        return Expr("assert", e, (self.read(test, scope), follow(body, scope)))

    def local(self, e, scope, follow):
        value = self.read(e["value"], scope)
        inner = scope.copy()
        p = e["pattern"]
        self.bind(p, inner)
        return Expr("bind", e, (value, follow(e["body"], inner)), p.get("slot"))

    def bind(self, p, scope, *, data_buffer=False, payload=None):
        if p["op"] not in ("bind", "any"):
            self.error(p, "expected a variable or wildcard")
        ty = p["type"]
        element = ty[2] if array(ty) else ty
        if not (data_buffer and array(ty) or machine_records.get(self.records, element) or value(element)):
            self.error(p, "expected a checked value or an immutable array of checked values")
        if p["op"] == "bind":
            # Each variable has a compiler slot and a model binder.
            # They differ only for arms that name the same payload.
            if p["slot"] in scope:
                self.error(p, "duplicate local slot")
            binder = p if payload is None else payload
            scope[p["slot"]] = ty, binder["slot"]

    def match(self, e, scope, follow):
        ty = e["subject"]["type"]
        if not option(ty) or not value(ty):
            self.error(e["subject"], "expected an option of a scalar in this match")
        arg = self.read(e["subject"], scope)
        branches = {"None": [], "Some": []}
        fallback = None
        for case in e["cases"]:
            pat = case["pattern"]
            if pat["type"] != ty:
                self.error(pat, "option pattern has a different type from its subject")
            if "guard" in case and case["guard"]["type"] != BOOL:
                self.error(case["guard"], "expected a Boolean guard")
            if fallback is not None:
                self.error(pat, "put the default at the end of an option match")
            if pat["op"] == "any" and "guard" not in case:
                fallback = case["body"]
                continue
            if (pat["op"] != "construct" or pat["family"] != "option"
                    or pat["name"] not in branches):
                self.error(pat, "use None, Some or a final unguarded wildcard")
            fields = [] if pat["name"] == "None" else [ty[2]]
            if [p["type"] for p in pat["args"]] != fields:
                self.error(pat, "wrong payload for this option constructor")
            group = branches[pat["name"]]
            if group and "guard" not in group[-1]:
                self.error(pat, "a preceding arm already covers this constructor")
            group.append(case)

        missing = [group for group in branches.values() if not group or "guard" in group[-1]]
        if fallback is None and missing:
            self.error(e, "expected an exhaustive option match")
        if fallback is not None and not missing:
            self.error(e, "both constructors already have a default")

        # Resolve every Some binder in its own scope. All these slots
        # refer to the single payload supplied by the option eliminator.
        payload = next((p for c in branches["Some"] for p in c["pattern"]["args"]
                        if p["op"] == "bind"), dict(op="any"))
        extra = ()
        default = None
        if fallback is not None:
            default = follow(fallback, scope)
            if len(missing) == 2:
                # Share the computation, without executing the default.
                # Otherwise a nest of guarded matches doubles at each level.
                extra = (default,)
                default = Expr("otherwise", fallback)

        def compile_group(group):
            result = default
            for case in reversed(group):
                inner = scope.copy()
                for p in case["pattern"]["args"]:
                    self.bind(p, inner, payload=payload)
                body = follow(case["body"], inner)
                if "guard" in case:
                    condition = self.read(case["guard"], inner)
                    result = Expr("choose", e, (condition, body, result))
                else:
                    result = body
            return result

        no = compile_group(branches["None"])
        yes = compile_group(branches["Some"])
        return Expr("match", e, (arg, no, yes, *extra), payload)

    def read(self, e, scope):
        op = e["op"]
        if op == "var":
            binding = scope.get(e["slot"])
            if binding is None or binding[0] != e["type"]:
                self.error(e, "unbound or polymorphic local variable")
            return Expr("var", e, atom=binding[1])
        if op == "assert":
            return self.assertion(e, scope, self.read)
        if op == "empty_option":
            if e["type"] != INT:
                self.error(e, "expected int as the result of Option.get")
            self.checked_get = True
            return Expr("unreachable", e)
        if op == "unreachable":
            test = e["test"]
            if (test["type"] != BOOL or test["op"] != "construct"
                    or test["family"] != "bool" or test["name"] != "false" or test["args"]):
                self.error(test, "use assert condition followed by a semicolon and the result")
            return Expr("unreachable", e)
        if op == "let":
            return self.local(e, scope, self.read)
        if op == "match":
            return self.match(e, scope, self.read)
        if op == "search":
            self.error(e, "return the Iarray search directly, without nesting")
        if op == "fold":
            self.error(e, "return Iarray.fold_left directly, without nesting")
        if op == "tabulate":
            self.error(e, "return the immutable array directly, without nesting")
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
            if "scheduleLabels" in e:
                self.error(e, "use labelled arguments only in a validated parallel call")
            scope = self.functions
            library = self.libraries.get(e["unit"]) if op == "import" else None
            if op == "import":
                source = library or self.provider
                if source is None or name not in source.functions:
                    self.error(e, "expected the checked provider for this call")
                scope = source.functions
                if not scope[name][0].get("public", True):
                    self.error(e, "the imported operation is private")
            if name not in scope:
                self.error(e, "expected an earlier function")
            fn, body = scope[name]
            if body.op in ("entry", "search"):
                self.error(e, "use a search or validated call as an entry point")
            if body.op == "fold":
                self.error(e, "use a fold as an entry point, not a scalar helper")
            types = instance(fn, [a["type"] for a in e["args"]], e["type"])
            if types is None or array(fn["output"]):
                self.error(e, "expected a full call with consistent scalar types")
            # Bind both targets now. Proof search can enter the
            # provider and its private helpers without changing scope
            # in the caller's continuation. Names may overlap.
            guard = scope[fn["requires"]["name"]] if "requires" in fn else None
            return Expr("call", e, args, name, types, scope[name], guard, library)
        if name == "/":
            return Expr("divide", e, args)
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
