"""Resolve machine expressions once for the AnTT model and proof search.

The constructors below are strict except for choose. Let bindings
remain explicit even when the continuation never reads the binder.
"""
from dataclasses import dataclass

from diagnostics import Issue
from lower import indexed
from machine_types import BOOL, array, scalar


@dataclass(frozen=True)
class Expr:
    op: str
    source: dict
    args: tuple = ()
    atom: object = None


def slot(p):
    return indexed("x", p["slot"]) if p["op"] == "bind" else "_"


class Reader:
    def __init__(self, file):
        self.file = file
        self.functions = {}
        self.wraps = []

    def error(self, e, reason):
        raise Issue(self.file, e["span"], "V201", "unsupported", reason)

    def function(self, d):
        if d["kind"] != "function" or d["recursive"] or "body" not in d:
            self.error(d, "expected a nonrecursive machine function with a direct body")
        scope = {}
        for p in d["params"]:
            self.bind(p, scope)
        if not scalar(d["output"]):
            self.error(d, "return an integer, a Boolean or a parameter value")
        if d["check"] and d["output"] != BOOL:
            raise Issue(d.get("check_file", self.file), d["check"], "V201", "unsupported",
                        "[@@vox.check] requires a Boolean property")
        body = self.read(d["body"], scope)
        self.functions[d["name"]] = d
        return body

    def bind(self, p, scope):
        if p["op"] not in ("bind", "any"):
            self.error(p, "expected a variable or wildcard")
        ty = p["type"]
        if not (scalar(ty) or (array(ty) and scalar(ty[2]))):
            self.error(p, "expected a scalar or an immutable array of scalars")
        if p["op"] == "bind":
            scope[p["slot"]] = ty

    def read(self, e, scope):
        op = e["op"]
        if op == "var":
            if scope.get(e["slot"]) != e["type"]:
                self.error(e, "unbound or polymorphic local variable")
            return Expr("var", e, atom=e["slot"])
        if op == "let":
            value = self.read(e["value"], scope)
            inner = scope.copy()
            p = e["pattern"]
            self.bind(p, inner)
            return Expr("bind", e, (value, self.read(e["body"], inner)), p.get("slot"))
        if op == "integer":
            if e["value"] not in (-1, 0, 1):
                self.error(e, "use -1, 0, 1, min_int or max_int in a unit step")
            return Expr("int", e, atom=e["value"])
        if op in ("min_int", "max_int"):
            return Expr(op, e)
        if op == "construct" and e["family"] == "bool":
            return Expr("bool", e, atom=e["name"] == "true")
        if op not in ("if", "primitive", "call"):
            self.error(e, "expected a scalar expression, a local call or an immutable array read")
        args = tuple(self.read(a, scope) for a in e["args"])
        if op == "if":
            return Expr("choose", e, args)
        name = e["name"]
        if op == "call":
            fn = self.functions.get(name)
            if not fn or fn["inputs"] != [a["type"] for a in e["args"]] or fn["output"] != e["type"]:
                self.error(e, "expected a full local call without type specialization")
            return Expr("call", e, args, name)
        if name in ("+", "-"):
            x, y = args
            if name == "+" and x.op == "int" and y.op != "int":
                x, y = y, x
            if y.op != "int" or y.atom == 0:
                self.error(e, "expected an integer step by one")
            step = "inc" if (name == "+") == (y.atom == 1) else "dec"
            if "wrap" in e:
                self.wraps.append(dict(operation=step, span=e["span"], attribute=e["wrap"]))
                step = "wrap" + step.title()
            return Expr(step, e, (x,))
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
