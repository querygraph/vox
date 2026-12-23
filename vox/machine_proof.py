"""Proof search for one nonrecursive module.

Interpret the same expression constructors as Machine. A continuation
takes the symbolic value and the branch assumptions. Every returned
string must elaborate against the generated program in both kernels.
"""
import data_map
import machine_fold
import machine_promise as promise
import machine_records
from diagnostics import Issue
from lower import indexed
from machine_example import counterexample
from machine_equality import equality
from machine_certificate import Large
from machine_goal import Buffer, Goal, LIMIT, LOW, HIGH, ORIGIN, Optional, bounds
from machine_order import Fact, Term
from machine_path import Branch
from machine_digits import literal, constant, product
from machine_limits import endpoint
from machine_ir import scale
from machine_types import POSITION, INT, MAYBE_INT, render


def bind(pattern, value, env):
    slots = env.copy()
    if pattern["op"] == "bind":
        slots[pattern["slot"]] = value
    return slots


def pair(*items):
    return "(" + ", ".join(items) + ")"


def lam(name, body):
    return f"(λ {name}. {body})"


class Binding:
    """The next step binds a value to a local or a parameter."""

    def __init__(self, resume):
        self.resume = resume

    def __call__(self, value, path):
        return self.resume(value, path)


class Solver:
    def __init__(self, module, budget):
        self.module, self.budget = module, budget
        self.names = 0
        self.copies = budget.remaining
        self.ranges = {}
        self.completed = {}
        self.fold_phase = None

    def fresh(self):
        self.names += 1
        return indexed("q", self.names)

    def lift(self, name):
        self.fn, _ = self.module.functions[name]
        goal = Goal(self.fn, self.module.target)
        return data_map.lift(goal, self.fn, self.leaf)

    def theorem(self, name):
        self.fn, _ = self.module.functions[name]
        self.fold_phase = None
        copies = self.copies if name in self.module.linear else None
        self.goal = Goal(self.fn, self.module.target, copies=copies)
        if entry := self.fn.get("entry"):
            name = entry.worker["name"]
            prior = self.completed.get(name)
            if prior is None:
                raise Issue(self.module.file, entry.use["span"], "V302", "proof",
                            f"the entry calls {name}. Supply its entry proof alongside the worker proof.")
            for limit in prior.limits:
                self.goal.limit(limit)
            if self.goal.types != prior.types:
                raise ValueError("different evidence required at the validated call")
            call = " ".join([prior.name, *self.goal.binders])
            return self.goal.theorem([({}, f"{entry.verify} {self.goal.plan} ({call})")])
        clauses = []
        try:
            for patterns, args, order in self.goal.cases():
                self.arguments = args
                proof = self.definition(name, args, Branch(order, {}))
                clauses.append((patterns, proof))
        except Issue as problem:
            # Unwind the proof search before replaying a loop.
            if self.fold_phase and problem.code == "V302":
                witness = machine_fold.witness(self)
                if witness:
                    raise witness from None
            raise
        except Large as error:
            raise Issue(self.module.file, self.fn["span"], "V402", "resource",
                        f"this arithmetic proof needs {error} copies of a bound, raise --cases") from None
        theorem = self.goal.theorem(clauses)
        self.completed[name] = self.goal
        if (self.goal.range_only and not self.goal.task and "requires" not in self.fn
                and all(t == INT for t in self.fn["inputs"])):
            self.ranges[name] = self.goal
        return theorem

    def definition(self, name, args, path):
        def body(p):
            return self.call(name, args, p, self.result)

        if "requires" not in self.fn or self.goal.universal:
            return body(path)

        def check(ok, p):
            return self.choose(ok, p, body, lambda _: self.leaf("tt"))
        return self.call(self.fn["requires"]["name"], args, path, check)

    def call(self, name, arguments, path, k):
        return self.enter(self.module.functions[name], arguments, path, k)

    def enter(self, definition, arguments, path, k):
        fn, body = definition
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
        if self.fold_phase:
            error = None
            kind = "loop" if self.goal.counter else "fold"
            reason += f" for the {kind}'s " + self.fold_phase
        else:
            error = counterexample(self.module, self.goal, self.arguments, self.fn, e, path, missing, reason,
                                   limit=self.copies)
        if error:
            raise error
        name = self.fn["name"]
        message = f"{name} needs a proof of {reason}."
        for ref in dict.fromkeys(call[0] for call, _ in path.calls):
            message += f" Vox knows only the rule of {ref.unit}.{ref.name} here, not its definition."
        if self.goal.search:
            message += (" This check tries every live position. No failing search was reproduced"
                        " from the start of the input.")
        if self.fold_phase in ("induction step", "return value"):
            marker = self.fn.get("invariant")
            if marker:
                message += f" The invariant {marker['name']} may be too weak."
            else:
                message += (" Try [@@vox.invariant keeps] with a Boolean function keeps taking"
                            " the same inputs, then the number visited and the current accumulator.")
            message += " No example was found starting from the initial value on a short input."
        if self.fn.get("public", True):
            message += f" Use vox model {self.module.file} --goal {name} for a template."
        raise Issue(self.module.file, e.get("check", e["span"]), "V302", "proof", message,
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

    def truth(self, value, path, source, reason, accept):
        if value is True:
            return accept("refl")
        bit = path.bit(value)
        if bit and bit[0]:
            return accept(bit[1])
        contrary = self.goal.refine(path.order).contradiction()
        if contrary:
            return self.leaf(contrary)
        self.fail(source, path, reason)

    def compare(self, value, path):
        ref = self.fn["same_as"]["name"]
        original, source = self.module.functions[ref]
        _, callback = source.args
        env = {}
        for p, v in zip(original["params"], self.arguments, strict=True):
            env = bind(p, v, env)
        env = bind(source.source["index"], Term(POSITION), env)

        def failed(branch, missing=None):
            self.fail(self.fn["body"], branch, f"the result of {ref} at this position", missing)

        def agree(expected, branch):
            return self.leaf(equality(self.goal, branch, expected, value, failed))

        return self.eval(callback, env, path, agree)

    def result(self, value, path):
        body = self.fn["body"]
        if self.goal.search:
            if not self.goal.criterion:
                return self.leaf("tt")
            criterion = self.fn[self.goal.criterion]["name"]

            def failed(branch, missing=None):
                what = "the first match of " if self.goal.criterion == "first" else "the outcome using "
                self.fail(body, branch, what + criterion, missing)

            def compare(expected, branch):
                return self.leaf(equality(self.goal, branch, expected, value, failed))

            return self.call(criterion, [*self.arguments, Term(POSITION)], path, compare)
        if self.fn["check"]:
            return self.truth(value, path, body, "a true result on this path", self.leaf)
        safe = "tt"
        if self.goal.output == MAYBE_INT and value.value is not None:
            safe = self.fits(body, path, value.value)
        if self.goal.output == INT:
            safe = self.fits(body, path, value)
        if isinstance(value, machine_records.Row):
            items = [self.fits(body, path, v) for v, t in
                     zip(value.values, machine_records.fields(value.record), strict=True) if t == INT]
            if items:
                safe = items[0] if len(items) == 1 else pair(*items)
        key = "ensures_each" if self.goal.task else "ensures"
        if "same_as" in self.fn:
            return pair(safe, self.compare(value, path))
        if key not in self.fn:
            return self.leaf(safe)
        predicate = self.fn[key]["name"]
        args = list(self.arguments)
        if self.goal.task:
            args.append(Term(POSITION))

        def done(ok, p):
            return self.truth(ok, p, body, "postcondition " + predicate, self.leaf)
        post = self.call(predicate, [*args, value], path, done)
        return pair(safe, post)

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
        # Both traversals and workers must allow every live position.
        # Derive the length from the same captured argument.
        _, callback = e.args
        if callback.op == "mapped":
            proof = data_map.proof(self.fn, self.goal.buffer.name)
            return f"{self.goal.certify()} {self.leaf(proof)}"
        length = self.goal.buffer.length
        i = Term(POSITION)
        w = self.fresh()
        path = path.extend(Fact(ORIGIN, i, w + ".0"), Fact(i.shift(1), length, w + ".1"))
        inner = bind(e.source["index"], i, env)
        def run(branch):
            return self.eval(callback, inner, branch, k)

        if self.goal.universal:
            # Guard.Cases expects a checked local test followed by the
            # worker only on its true branch. Use the guard's own slots.
            check, test = self.module.functions[self.fn["requires"]["name"]]
            checked = {}
            for p, x in zip(check["params"], self.arguments, strict=True):
                checked = bind(p, x, checked)
            checked = bind(test.source["index"], i, checked)

            def admit(ok, current):
                return self.choose(ok, current, run, lambda _: self.leaf("tt"))

            proof = self.eval(test.args[1], checked, path, admit)
        else:
            proof = run(path)
        return f"{self.goal.certify()} (λ {i} {w}. {proof})"

    def eval(self, e, env, path, k):
        op = e.op
        if op == "fold":
            return machine_fold.prove(self, e, env, path, k)
        if op in ("init", "search"):
            return self.task(e, env, path, k)
        if op == "success":
            return self.eval(e.args[0], env, path, k)
        if op == "failure":
            if self.fn["check"] or "ensures_each" in self.fn or "same_as" in self.fn:
                self.fail(e.source, path, "a successful callback on this path")
            return self.leaf("tt")
        if op == "field":
            return self.eval(e.args[0], env, path, lambda row, p: k(row.values[e.atom], p))
        if op == "var":
            return k(env[e.atom], path)
        if op == "int":
            value = literal(e.atom)
            if abs(e.atom) > 1:
                self.goal.anchors[value.base] = e.atom
            return k(value, path)
        if op == "bool":
            return k(e.atom, path)
        if op in ("min_int", "max_int"):
            return k(LOW if op == "min_int" else HIGH, path)
        if op == "scale":
            def scaled(x, p):
                return self.multiply(e, x, p, k)
            return self.eval(e.args[0], env, path, Binding(scaled))
        if op == "unreachable":
            # Inconsistent paths have already been closed by assume.
            reason = "a present value in Option.get" if e.source["op"] == "empty_option" else "an unreachable branch"
            self.fail(e.source, path, reason)
        if op == "assert":
            test, body = e.args

            def confirm(ok, p):
                def resume(h):
                    return pair(h, self.eval(body, env, p, k))
                return self.truth(ok, p, e.source, "a true assertion", resume)
            return self.eval(test, env, path, confirm)
        if op == "bind":
            value, body = e.args

            def resume(x, p):
                return self.eval(body, bind(e.source["pattern"], x, env), p, k)
            return self.eval(value, env, path, Binding(resume))
        if op == "option":
            if not e.args:
                return k(Optional(), path)
            return self.eval(e.args[0], env, path, lambda v, p: k(Optional(v), p))
        if op == "otherwise":
            fallback, outer = env["otherwise"]
            return self.eval(fallback, outer, path, k)
        if op == "match":
            subject, no, yes, *shared = e.args
            # Capture variables at the match. Keep the facts learned by
            # testing the actual payload on the way to the wildcard.
            inner = dict(env, otherwise=(shared[0], env)) if shared else env

            def branch(item, p):
                if item.value is None:
                    return self.eval(no, inner, p, k)
                return self.eval(yes, bind(e.atom, item.value, inner), p, k)
            return self.eval(subject, env, path, branch)
        if op == "choose":
            test, yes, no = e.args

            def select(b, p):
                return self.choose(b, p, lambda q: self.eval(yes, env, q, k),
                                   lambda q: self.eval(no, env, q, k))
            return self.eval(test, env, path, select)

        def collect(args, p):
            if len(args) == len(e.args):
                return self.apply(e, args, p, k)

            def resume(v, q):
                return collect([*args, v], q)
            return self.eval(e.args[len(args)], env, p, Binding(resume) if op == "call" else resume)
        return collect([], path)

    def share(self, z, path, k, checked=None):
        # Name the actual computed value once. The same name can
        # occur in several later operations without copying its tree.
        if k == self.result and self.goal.range_only:
            if checked:
                return self.leaf(f"(Linear.final {checked})")
            return k(z, path)
        if not isinstance(k, Binding):
            post = k(z, path)
            return pair(checked, post) if checked else post
        x, path, scope = self.binding(z, path, checked)
        return scope(k(x, path))

    def binding(self, z, path, checked):
        x = Term(self.fresh())
        facts, hints = [], []
        if checked:
            h = self.fresh()
            facts.extend(bounds(LOW, x, HIGH, h))
        known = []
        for upper in (False, True):
            n = endpoint(path.order, self.goal.anchors, z, upper)
            if n is None:
                continue
            t = constant(n)
            if abs(n) > 1:
                self.goal.anchors[t.base] = n
            try:
                proof = path.order.prove(z, t) if upper else path.order.prove(t, z)
            except Large as error:
                # Postpone the resource diagnostic until the continuation
                # uses this proof. The choice of facts must stay the same
                # when offline verification rebuilds with another budget.
                proof = error
            if proof:
                p = self.fresh() + "h"
                a, b = (x, t) if upper else (t, x)
                hints.append((a, b, p, proof))
                facts.append(Fact(a, b, p))
                known.append(n)
        if len(known) != 2 or known[0] != known[1]:
            same = f"(Machine.same {x})"
            facts.extend((Fact(x, z, same), Fact(z, x, same)))

        def scope(out):
            for a, b, p, proof in reversed(hints):
                if p in out:
                    if isinstance(proof, Large):
                        raise proof
                    out = f"(Linear.remember {a} {b} {proof} {lam(p, out)})"
            if checked:
                out = f"(Linear.within {LOW} {HIGH} {x} {checked} {lam(h, out)})"
            return f"(let {x} = {z} in {out})"
        return x, path.extend(*facts), scope

    def divide(self, e, x, y, path, k):
        lower = ORIGIN.shift(1)
        positive = self.goal.prove(path.order, lower, y)
        if not positive:
            self.fail(e.source, path, "a positive divisor (the current scope of /)", (lower, y))
        q = Term(f"(Quotient.answer {x} {y})")
        # Keep the same fact when the caller binds the quotient
        # first and checks the sign of the dividend later.
        def continue_in(ends, p):
            lo, hi = ends

            def within(value):
                return self.interval(e.source, p, lo, value, hi, "the range of a quotient")
            proof = f"(Quotient.fits {lo} {hi} {x} {y} {within(ORIGIN)} {within(x)})"
            return k(q, p.extend(*bounds(lo, q, hi, proof)))

        if self.goal.prove(path.order, ORIGIN, x):
            post = continue_in((ORIGIN, x), path)
        elif self.goal.prove(path.order, x, ORIGIN):
            post = continue_in((x, ORIGIN), path)
        elif k == self.result and self.goal.range_only:
            post = continue_in((LOW, HIGH), path)
        else:
            yes = self.assume(path, [(ORIGIN, x)], (ORIGIN, x), continue_in)
            no = self.assume(path, [(x.shift(1), ORIGIN)], (x, ORIGIN), continue_in)
            post = f"(Machine.total {ORIGIN} {x} {yes} {no})"
        return pair(positive, post)

    def multiply(self, e, x, path, k):
        factor, swapped = e.atom
        steps = []

        def step(op, a, b):
            nonlocal path
            z = a.combine(op, b)
            value, path, scope = self.binding(z, path, self.fits(e.source, path, z))
            steps.append(scope)
            return value

        y = scale(x, ORIGIN, factor, step)
        proof = pair(product(x, factor, swapped), k(y, path))
        for scope in reversed(steps):
            proof = scope(proof)
        return proof

    def observe(self, array, index, valid, path, k):
        def case(payload):
            eq = self.fresh()
            cell, current = path.read(array, index, valid, tag=eq, payload=payload)
            contrary = current.contradiction()
            return lam(eq, self.leaf(contrary) if contrary else k(cell, current))

        value = self.fresh()
        return pair(case(None), lam(value, case(value)))

    def receive(self, e, args, path, k):
        """Continue with the one result of a promised call, knowing only its rule."""
        library, (fn, _) = e.library, e.callee
        ref = promise.of(library.unit, fn)
        key = ref, tuple(map(str, e.types)), tuple(map(str, args))
        if found := path.answer(key):
            answer, value = found
            return f"({answer}.1.1.1 _ {k(value, path)})"

        def holds(ok, p):
            return self.truth(ok, p, e.source, f"{library.unit}.{fn['name']} requires {e.requires}", self.leaf)
        pre = self.enter(e.guard, args, path, holds) if e.requires else "refl"
        kept = " ".join([ref.proof, *map(render, e.types), *self.discharge(library.contract(fn["name"]), args, path), pre])
        answer, x = self.fresh(), self.fresh()
        # The rule holds for every type, so it can't say that an integer is in range.
        output = fn["output"]
        value = Term(x) if INT in (output, e.types[output[1]] if output[0] == "param" else None) else x
        if output == INT:
            path = path.extend(*bounds(LOW, value, HIGH, answer + ".1.0"))
        path = path.remember(key, (answer, value))

        def accept(ok, p):
            return self.choose(ok, p, lambda q: k(value, q), lambda _: self.leaf("tt"))
        rule = library.functions[fn["ensures"]["name"]]
        rest = self.enter(rule, [*args, value], path, accept)
        return (f"(let {answer} = {kept} in (let {x} = {answer}.0 in "
                f"({answer}.1.1.1 _ ({answer}.1.1.0 _ {rest}))))")

    def discharge(self, contract, args, path):
        """Give a library's rule the actual inputs and a proof of each premise."""
        terms, known = {LOW.base: LOW, HIGH.base: HIGH, LIMIT.base: LIMIT, ORIGIN.base: ORIGIN}, {}
        for name, formal, x in zip(contract.arguments, contract.inputs, args, strict=True):
            known[name] = str(x.name if isinstance(x, Buffer) else str(x).lower() if isinstance(x, bool) else x)
            if isinstance(formal, Buffer):
                terms[formal.length.base] = x.length
                if formal.cells:
                    known[formal.cells] = x.cells
            elif isinstance(formal, Term):
                terms[formal.base] = x
        for fact in contract.facts:
            a, b = (terms[t.base].shift(t.offset) for t in (fact.left, fact.right))
            proof = self.goal.prove(path.order, a, b)
            if not proof:
                raise ValueError("a checked argument must satisfy the library's bounds")
            known[fact.proof] = proof
        known.update((proof, self.goal.limit(x)) for x, proof in contract.limits.items())
        return [known.get(x, x) for x in contract.binders[contract.context:]]

    def apply(self, e, args, path, k):
        op = e.op
        if op == "record":
            items = machine_records.values(e.source, args, lambda r, i: r.values[i])
            return k(machine_records.Row(e.atom, items), path)
        if op == "call":
            # The arguments have already been evaluated. A final call
            # can reuse the exact scalar range theorem in this module.
            # A provider's private helper may have the same name.
            if (k == self.result and self.goal.range_only and e.atom in self.ranges
                    and e.callee is self.module.functions[e.atom]):
                try:
                    proof = self.ranges[e.atom].at_integers(self.goal, args, path.order)
                except Large:
                    # Reuse is optional. Only charge for proofs we need.
                    proof = None
                if proof:
                    return self.leaf(proof)
            promised = e.library and promise.promised(e.callee[0])
            if not e.requires:
                return self.receive(e, args, path, k) if promised else self.enter(e.callee, args, path, k)

            def invoke(ok, current):
                def checked(proof):
                    body = self.receive(e, args, current, k) if promised else self.enter(e.callee, args, current, k)
                    return pair(proof, body)
                name = e.source["unit"] + "." + e.atom if e.imported else e.atom
                return self.truth(ok, current, e.source, f"{name} requires {e.requires}", checked)
            return self.enter(e.guard, args, path, invoke)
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
            if a.optional:
                post = self.observe(a, i, p, path, k)
            else:
                cell, path = path.read(a, i, p)
                post = k(cell, path)
            return pair(pair(positive, inside), lam(p, post))
        if op == "divide":
            return self.divide(e, *args, path, k)
        if op in ("inc", "dec"):
            x = args[0].shift(1 if op == "inc" else -1)
            proof = self.fits(e.source, path, x)
            if x.tree:
                return self.share(x, path, k, proof)
            return pair(proof, k(x, path))

        def branch(value, *facts):
            return self.assume(path, facts, value, k)

        x = args[0]
        if op == "wrapInc":
            return pair(branch(x.shift(1), (x.shift(1), HIGH)), branch(LOW, (HIGH, x)))
        if op == "wrapDec":
            return pair(branch(x.shift(-1), (LOW.shift(1), x)), branch(HIGH, (x, LOW)))
        y = args[1]
        if op in ("add", "sub", "wrapAdd", "wrapSub"):
            z = x.combine("plus" if op in ("add", "wrapAdd") else "minus", y)
            if op in ("add", "sub"):
                proof = self.fits(e.source, path, z)
                return self.share(z, path, k, proof)
            below = z.combine("minus", LOW).combine("plus", HIGH).shift(1)
            above = z.combine("minus", HIGH).combine("plus", LOW).shift(-1)

            def resume(value, p):
                return self.share(value, p, k)

            def upper(value, p):
                return pair(self.assume(p, [(HIGH.shift(1), z)], above, resume),
                            self.assume(p, [(z, HIGH)], z, resume))
            return pair(self.assume(path, [(z.shift(1), LOW)], below, resume),
                        self.assume(path, [(LOW, z)], z, upper))
        if op == "less":
            return pair(branch(True, (x.shift(1), y)), branch(False, (y, x)))
        if op == "atMost":
            return pair(branch(True, (x, y)), branch(False, (y.shift(1), x)))
        if op == "equal":
            return pair(branch(True, (x, y), (y, x)),
                        branch(False, (x.shift(1), y)), branch(False, (y.shift(1), x)))
        raise ValueError(f"unexpected machine operation {op}")
