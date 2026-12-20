"""Produce a predicate transformer for the captured native module.

The bounds are variables. A safety proof will apply to any target
satisfying the displayed ordering, including the recorded target.
"""
from pathlib import Path

import lower
import machine_digits as digits
import machine_parallel as parallel
from machine_goal import Goal
from machine_ir import BINARY, Reader, slot
from machine_proof import Solver
from machine_types import HI, LO, claim, render, target
import user_program

LIBRARY = Path(__file__).with_name("machine.in")
HEADER = """pub mod Machine
from std.Bool use Bool, false, true
from std.Int use ℤ, pos as pos₀, suc_ℤ, pred_ℤ
from std.Nat use zero as zero₀
from std.Path use ◌≡◌, refl"""


def expression(e, impl="Machine", position=None):
    op = e.op
    if op == "int":
        v = digits.literal(e.atom)
    elif op == "bool":
        v = "true" if e.atom else "false"
    elif op == "var":
        v = lower.indexed("x", e.atom)
    elif op in ("min_int", "max_int"):
        v = LO if op == "min_int" else HI
    else:
        args = [expression(arg, impl, position) for arg in e.args]
        if op == "failure":
            return parallel.failure(position, e.atom)
        if op == "success":
            return lower.app("Parallel.success", args)
        if op == "bind":
            x = slot(e.source["pattern"])
            return f"({impl}.bind {args[0]} (λ {x}. {args[1]}))"
        if op == "call":
            xs = [lower.indexed("a", i) for i in range(len(args))]
            term = lower.app(e.atom if impl == "Machine" else parallel.run(e.atom), [LO, HI, *xs])
            for x, a in reversed(list(zip(xs, args))):
                term = f"({impl}.bind {a} (λ {x}. {term}))"
            return term
        if op in ("inc", "dec", "wrapInc", "wrapDec") or op in BINARY:
            args = [LO, HI, *args]
        return lower.app(impl + "." + op, args)
    return f"({impl}.value {v})"


def function(d, body, checked):
    access = "pub " if d.get("public", True) else ""
    types = [f"{{{a} : Type 0}}" for a in lower.parameters(d)]
    args = " → ".join([*types, "ℤ", "ℤ", *map(render, d["inputs"])])
    params = [slot(p) if p["op"] == "bind" else lower.indexed("z", i)
              for i, p in enumerate(d["params"])]
    params = " ".join([LO, HI, *params])
    name = d["name"]

    def define(label, ty, value, visibility=access):
        return (f"abbrev {visibility}{label} : {args} → {ty}\n"
                f"{label} {params} =\n  {value}")

    if body.op == "init":
        return define(name, "Parallel.Plan " + render(d["output"][2]),
                      parallel.plan(body, expression))
    result = render(d["output"])
    if not checked:
        return define(name, "Machine.Calc " + result, expression(body))

    # Keep the ordinary helper's public type stable when the first
    # parallel call is added. Its implementation also supplies a
    # unique result for use by the scheduler.
    helper = parallel.run(name)
    program = define(helper, "Checked.Program " + result, expression(body, "Checked"), "")
    return program + "\n\n" + define(name, "Machine.Calc " + result, f"({helper} {params}).0")


class Module:
    def __init__(self, file, report, declarations):
        self.file = file
        self.target = target(report)
        reader = Reader(file, self.target)
        self.functions = {}
        # Use the same name rules as a pure algebraic module. Reserve
        # every generated declaration before reading the first body.
        seen = {claim(d).split(".")[1] for d in declarations if d["kind"] == "function"}
        seen.update("finish_" + d["name"] for d in declarations if d.get("body", {}).get("op") == "init")
        for d in declarations:
            lower.declare(d, seen, reader.error)
            body = reader.function(d)
            if body.op == "init":
                d = dict(d, task=parallel.call(d, body))
            self.functions[d["name"]] = d, body
        self.wraps = reader.wraps
        self.extra = parallel.contract(self.functions)
        self.support = {"Code/Machine.antt": LIBRARY.read_bytes()}
        self.linear = reader.linear
        if self.linear:
            self.support["Code/Digits.antt"] = digits.library(self.target, reader.literals)
            self.support["Code/Linear.antt"] = LIBRARY.with_name("linear.in").read_bytes()
        self.parallel = parallel.support(file, report, reader.sites)
        self.support.update(self.parallel)
        self.automatic = {claim(d): name for name, (d, _) in self.functions.items()}

    def code(self):
        header = HEADER
        if self.linear:
            header += "\npub mod Linear\npub mod Digits"
        if self.parallel:
            header += "\n" + parallel.IMPORTS
        elif self.linear:
            header += "\nfrom std.Nat use suc as suc₀"
        functions = (function(d, body, bool(self.parallel)) for d, body in self.functions.values())
        return "\n\n".join([header, *functions]) + "\n"

    def goal(self, name):
        d, _ = self.functions[name]
        if not d.get("public", True):
            raise ValueError(f"the proof must name an exported function, got {name}")
        goal = Goal(d, self.target)
        if name in self.linear:
            for key in digits.NAMES:
                if key in goal.anchors:
                    goal.limit(key)
        return goal.manual()

    def model(self):
        goals = {n: self.goal(n) for n, (d, _) in self.functions.items() if d.get("public", True)}
        return dict(**self.extra, target=self.target, wraps=self.wraps, code=self.code(), automatic=self.automatic,
                    goals=goals, support={p: data.decode() for p, data in self.support.items()})

    def written(self, targets):
        return {claim: self.goal(fn)["goal"] for claim, fn in targets.items() if claim.startswith("proof_")}

    def prove(self, text, budget, targets=None):
        targets = self.automatic if targets is None else targets
        solver = Solver(self, budget)
        proofs = [solver.theorem(fn) for key, fn in self.automatic.items() if key in targets]
        proofs.extend(self.written(targets).values())
        code = self.code() + "\n" + "\n\n".join(proofs) + "\n"
        return {"Lib.antt": user_program.main_module(text),
                "Code.antt": code.encode(), **self.support}

    def audit(self, targets, statements):
        if self.parallel:
            parallel.audit(statements)
            targets = {k: v for k, v in targets.items() if k not in parallel.CLAIMS}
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
            elif "task" in self.functions[function][0]:
                if not parallel.law(end, function):
                    raise ValueError(f"{name} must conclude Parallel.Verified on the compiled {function}")
            elif not end.startswith(f'"vox.Code.{function}" '):
                raise ValueError(f"{name} must conclude a postcondition on the compiled {function}")
