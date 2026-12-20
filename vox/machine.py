"""Produce a predicate transformer for the captured native module.

The bounds are variables. A safety proof will apply to any target
satisfying the displayed ordering, including the recorded target.
"""
from pathlib import Path

import lower
from machine_ir import Reader, slot
from machine_types import render, target

LIBRARY = Path(__file__).with_name("machine.in")
HEADER = """pub mod Machine
from std.Bool use Bool, false, true
from std.Int use ℤ, pos as pos₀, suc_ℤ, pred_ℤ
from std.Nat use zero as zero₀
from std.Path use ◌≡◌, refl"""

LO, HI, CAP = "lo₀", "hi₀", "cap₀"
ZERO = "(pos₀ zero₀)"


def expression(e):
    op = e.op
    if op == "int":
        v = {-1: f"(pred_ℤ {ZERO})", 0: ZERO, 1: f"(suc_ℤ {ZERO})"}[e.atom]
    elif op == "bool":
        v = "true" if e.atom else "false"
    elif op == "var":
        v = lower.indexed("x", e.atom)
    elif op in ("min_int", "max_int"):
        v = LO if op == "min_int" else HI
    else:
        args = [expression(arg) for arg in e.args]
        if op == "bind":
            x = slot(e.source["pattern"])
            return f"(Machine.bind {args[0]} (λ {x}. {args[1]}))"
        if op == "call":
            xs = [lower.indexed("a", i) for i in range(len(args))]
            term = lower.app(e.atom, [LO, HI, *xs])
            for x, a in reversed(list(zip(xs, args))):
                term = f"(Machine.bind {a} (λ {x}. {term}))"
            return term
        if op in ("inc", "dec", "wrapInc", "wrapDec"):
            args = [LO, HI, *args]
        return lower.app("Machine." + op, args)
    return f"(Machine.value {v})"


def claim(d):
    prefix = "check_" if d["check"] else "safe_"
    return "Code." + prefix + d["name"]


def function(d, body):
    access = "pub " if d.get("public", True) else ""
    types = [f"{{{a} : Type 0}}" for a in lower.parameters(d)]
    signature = " → ".join([*types, "ℤ", "ℤ", *map(render, d["inputs"]),
                            "Machine.Calc " + render(d["output"])])
    params = " ".join([d["name"], LO, HI, *(slot(p) for p in d["params"])])
    return f"abbrev {access}{d['name']} : {signature}\n{params} =\n  {expression(body)}"


class Module:
    def __init__(self, file, report, declarations):
        self.file = file
        self.target = target(report)
        reader = Reader(file)
        self.functions = {}
        # Use the same name rules as a pure algebraic module. Reserve
        # every generated declaration before reading the first body.
        seen = {claim(d).split(".")[1] for d in declarations if d["kind"] == "function"}
        for d in declarations:
            lower.declare(d, seen, reader.error)
            body = reader.function(d)
            self.functions[d["name"]] = d, body
        self.automatic = {claim(d): name for name, (d, _) in self.functions.items()}

    def code(self):
        return "\n\n".join([HEADER, *(function(d, body) for d, body in self.functions.values())]) + "\n"

    def model(self):
        return dict(target=self.target, code=self.code(), automatic=self.automatic,
                    support={"Code/Machine.antt": LIBRARY.read_text()})
