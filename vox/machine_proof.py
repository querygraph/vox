"""Proof search for one nonrecursive module.

Interpret the same expression constructors as Machine. A continuation
takes the symbolic value and the branch assumptions. Every returned
string must elaborate against the generated program in both kernels.
"""
from diagnostics import Issue
from lower import indexed
from machine_example import counterexample
from machine_goal import Goal, LOW, HIGH, ORIGIN
from machine_order import Fact, Term
from machine_parallel import POSITION
from machine_path import Branch
from machine_types import INT


def bind(pattern, value, env):
    slots = env.copy()
    if pattern["op"] == "bind":
        slots[pattern["slot"]] = value
    return slots


def pair(*items):
    return "(" + ", ".join(items) + ")"


def lam(name, body):
    return f"(λ {name}. {body})"


class Solver:
    def __init__(self, module, budget):
        self.module, self.budget = module, budget
        self.names = 0

    def fresh(self):
        self.names += 1
        return indexed("q", self.names)

    def theorem(self, name):
        self.fn, _ = self.module.functions[name]
        self.goal = Goal(self.fn, self.module.target)
        path = Branch(self.goal.order, {})
        proof = self.call(name, self.goal.inputs, path, self.result)
        return self.goal.theorem(proof)

    def call(self, name, arguments, path, k):
        fn, body = self.module.functions[name]
        env = {}
        for p, v in zip(fn["params"], arguments, strict=True):
            env = bind(p, v, env)
        return self.eval(body, env, path, k)

    def leaf(self, proof):
        if self.budget.remaining <= 0:
            raise Issue(self.module.file, self.fn["span"], "V402", "resource",
                        "machine proof needs more execution paths, raise --cases")
        self.budget.remaining -= 1
        # One line per branch, also used to bound offline reconstruction.
        return "\n    " + proof

    def fail(self, e, path, reason, missing=None):
        error = counterexample(self.module, self.goal, self.fn, e, path, missing, reason)
        if error:
            raise error
        name = self.fn["name"]
        message = f"{name} needs a proof of {reason}."
        if self.fn.get("public", True):
            message += f" Use vox model {self.module.file} --goal {name} for a template."
        raise Issue(self.module.file, e["span"], "V302", "proof", message,
                    goal=reason, function=name)

    def interval(self, e, path, lo, x, hi, reason):
        proofs = []
        for a, b in [(lo, x), (x, hi)]:
            proof = self.goal.prove(path.order, a, b)
            if not proof:
                self.fail(e, path, reason, (a, b))
            proofs.append(proof)
        return pair(*proofs)

    def fits(self, e, path, x):
        return self.interval(e, path, LOW, x, HIGH, "a result within min_int and max_int")

    def result(self, value, path):
        if self.fn["check"]:
            if value is True:
                return self.leaf("refl")
            bit = path.bit(value)
            if bit and bit[0]:
                return self.leaf(bit[1])
            contrary = self.goal.refine(path.order).contradiction()
            if contrary:
                return self.leaf(contrary)
            self.fail(self.fn["body"], path, "a true result on this path")
        if self.goal.output == INT:
            return self.leaf(self.fits(self.fn["body"], path, value))
        return self.leaf("tt")

    def assume(self, path, inequalities, value, k):
        facts = [Fact(a, b, self.fresh()) for a, b in inequalities]
        path = path.extend(*facts)
        contrary = path.contradiction()
        proof = self.leaf(contrary) if contrary else k(value, path)
        for fact in reversed(facts):
            proof = lam(fact.proof, proof)
        return proof

    def choose(self, value, path, yes, no):
        if isinstance(value, bool):
            return (yes if value else no)(path)

        def branch(bit, k):
            p = self.fresh()
            known = path.bit(value)
            if known and known[0] != bit:
                args = (known[1], p) if bit else (p, known[1])
                proof = self.leaf(f"(Machine.conflict {args[0]} {args[1]})")
            else:
                proof = k(path.record(value, bit, p))
            return lam(p, proof)

        return f"(Machine.split {value} {branch(True, yes)} {branch(False, no)})"

    def task(self, e, env, path, k):
        # The scheduler supplies a position for every possible call.
        # Derive the length from the same captured argument.
        _, callback = e.args
        length = self.goal.buffer.length
        i = Term(POSITION)
        w = self.fresh()
        path = path.extend(Fact(ORIGIN, i, w + ".0"), Fact(i.shift(1), length, w + ".1"))
        inner = bind(e.source["index"], i, env)
        proof = self.eval(callback, inner, path, k)
        return f"{self.goal.certify()} (λ {i} {w}. {proof})"

    def eval(self, e, env, path, k):
        op = e.op
        if op == "init":
            return self.task(e, env, path, k)
        if op == "success":
            return self.eval(e.args[0], env, path, k)
        if op == "failure":
            if self.fn["check"]:
                self.fail(e.source, path, "a successful callback on this path")
            return self.leaf("tt")
        if op == "var":
            return k(env[e.atom], path)
        if op == "int":
            return k(ORIGIN.shift(e.atom), path)
        if op == "bool":
            return k(e.atom, path)
        if op in ("min_int", "max_int"):
            return k(LOW if op == "min_int" else HIGH, path)
        if op == "bind":
            value, body = e.args

            def resume(x, p):
                return self.eval(body, bind(e.source["pattern"], x, env), p, k)
            return self.eval(value, env, path, resume)
        if op == "choose":
            test, yes, no = e.args

            def select(b, p):
                return self.choose(b, p, lambda q: self.eval(yes, env, q, k),
                                   lambda q: self.eval(no, env, q, k))
            return self.eval(test, env, path, select)

        def collect(args, p):
            if len(args) == len(e.args):
                return self.apply(e, args, p, k)
            return self.eval(e.args[len(args)], env, p, lambda v, q: collect([*args, v], q))
        return collect([], path)

    def apply(self, e, args, path, k):
        op = e.op
        if op == "call":
            return self.call(e.atom, args, path, k)
        if op == "size":
            return k(args[0].length, path)
        if op == "read":
            a, i = args
            positive = self.goal.prove(path.order, ORIGIN, i)
            inside = self.goal.prove(path.order, i.shift(1), a.length)
            if not positive or not inside:
                missing = (i.shift(1), a.length) if positive else (ORIGIN, i)
                self.fail(e.source, path, "0 <= index < Iarray.length", missing)
            p = self.fresh()
            cell, path = path.read(a, i, p)
            return pair(pair(positive, inside), lam(p, k(cell, path)))
        if op in ("inc", "dec"):
            x = args[0].shift(1 if op == "inc" else -1)
            return pair(self.fits(e.source, path, x), k(x, path))

        def branch(value, *facts):
            return self.assume(path, facts, value, k)

        x = args[0]
        if op == "wrapInc":
            return pair(branch(x.shift(1), (x.shift(1), HIGH)), branch(LOW, (HIGH, x)))
        if op == "wrapDec":
            return pair(branch(x.shift(-1), (LOW.shift(1), x)), branch(HIGH, (x, LOW)))
        y = args[1]
        if op == "less":
            return pair(branch(True, (x.shift(1), y)), branch(False, (y, x)))
        if op == "atMost":
            return pair(branch(True, (x, y)), branch(False, (y.shift(1), x)))
        if op == "equal":
            return pair(branch(True, (x, y), (y, x)),
                        branch(False, (x.shift(1), y)), branch(False, (y.shift(1), x)))
        raise ValueError(f"unexpected machine operation {op}")
