"""Produce a predicate transformer for the captured native module.

The bounds are variables. A safety proof will apply to any target
satisfying the displayed ordering, including the recorded target.
"""
from pathlib import Path

import lower
from machine_goal import Goal
from machine_ir import Reader, slot
from machine_proof import Solver
from machine_types import HI, LO, ZERO, claim, render, target
import user_program

LIBRARY = Path(__file__).with_name("machine.in")
HEADER = """pub mod Machine
from std.Bool use Bool, false, true
from std.Int use ℤ, pos as pos₀, suc_ℤ, pred_ℤ
from std.Nat use zero as zero₀
from std.Path use ◌≡◌, refl"""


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
        self.wraps = reader.wraps
        self.automatic = {claim(d): name for name, (d, _) in self.functions.items()}

    def code(self):
        return "\n\n".join([HEADER, *(function(d, body) for d, body in self.functions.values())]) + "\n"

    def goal(self, name):
        d, _ = self.functions[name]
        if not d.get("public", True):
            raise ValueError(f"the proof must name an exported function, got {name}")
        return Goal(d, self.target).manual()

    def model(self):
        goals = {n: self.goal(n) for n, (d, _) in self.functions.items() if d.get("public", True)}
        return dict(target=self.target, wraps=self.wraps, code=self.code(), automatic=self.automatic,
                    goals=goals, support={"Code/Machine.antt": LIBRARY.read_text()})

    def written(self, targets):
        return {claim: self.goal(fn)["goal"] for claim, fn in targets.items() if claim.startswith("proof_")}

    def prove(self, text, budget, targets=None):
        targets = self.automatic if targets is None else targets
        solver = Solver(self, budget)
        proofs = [solver.theorem(fn) for key, fn in self.automatic.items() if key in targets]
        proofs.extend(self.written(targets).values())
        code = self.code() + "\n" + "\n\n".join(proofs) + "\n"
        return {"Lib.antt": user_program.main_module(text),
                "Code.antt": code.encode(), "Code/Machine.antt": LIBRARY.read_bytes()}

    def audit(self, targets, statements):
        for name, function in self.automatic.items():
            selected = [k for k in (name, "proof_" + function) if k in targets]
            if len(selected) != 1 or targets[selected[0]] != function:
                raise ValueError(f"expected exactly one proof of {name}")
        for name, function in targets.items():
            end = user_program.conclusion(statements[name])
            if name in self.automatic:
                d, _ = self.functions[function]
                if end != Goal(d, self.target).expected:
                    raise ValueError(f"incorrect checked predicate for {function}")
            elif name.startswith("proof_"):
                # Compare the entire type. An extra premise could make
                # the conclusion vacuous, even if it names our goal.
                if statements[name] != f'"vox.Code.Goal_{function}"':
                    raise ValueError(f"{name} must have exactly the generated type Code.Goal_{function}")
            elif not end.startswith(f'"vox.Code.{function}" '):
                raise ValueError(f"{name} must conclude a postcondition on the compiled {function}")
