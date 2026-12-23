"""State the checked contract for a machine function, including its inputs."""
from dataclasses import dataclass
from itertools import product

from lower import indexed, parameters, specialize
import data_map
import machine_certificate as certificate
import machine_contract
import machine_digits as digits
import machine_limits
import machine_parallel
import machine_pool
import machine_promise
import machine_records
from machine_search import Search
from machine_order import Term, Order, Fact
from machine_types import LO, HI, CAP, ZERO, POSITION, INT, array, claim, core, option, render, valid

LOW, HIGH, LIMIT, ORIGIN = map(Term, (LO, HI, CAP, ZERO))


@dataclass(frozen=True)
class Buffer:
    name: str
    cells: str | None
    optional: bool = False
    record: dict | None = None

    @property
    def length(self):
        return Term(self.name + ".0")


def bounds(lo, x, hi, premise):
    return Fact(lo, x, premise + ".0"), Fact(x, hi, premise + ".1")


@dataclass(frozen=True)
class Optional:
    value: object = None


class Goal:
    def __init__(self, d, target, *, copies=None):
        self.copies = copies
        self.anchors = {LO: target["minimum"], HI: target["maximum"], ZERO: 0}
        self.required = {}
        self.limits = {}
        self.function = d["name"]
        self.parameters = parameters(d)
        self.name = claim(d).removeprefix("Code.")
        self.types = [f"{{{a} : Type 0}}" for a in self.parameters]
        self.binders, self.arguments, self.facts, self.inputs = [], [], [], []
        self.options = {}
        self.records = d.get("layouts", {})
        given = [p.value for p in d.get("given", ())]
        for name, ty in machine_promise.assumptions(d.get("context", ())):
            self.parameter(name, ty)
        self.context = len(self.binders)
        self.parameter(LO, "ℤ")
        self.parameter(HI, "ℤ")
        self.less(LOW, ORIGIN.shift(-1))
        self.less(ORIGIN.shift(1), HIGH)
        if any(map(array, d["inputs"])):
            self.anchors[CAP] = target["arrayLimit"]
            self.parameter(CAP, "ℤ")
            self.less(ORIGIN, LIMIT)
            self.less(LIMIT, HIGH)

        for n, ty in enumerate(d["inputs"]):
            x = indexed("p", n)
            self.parameter(x, render(ty))
            self.arguments.append(x)
            self.inputs.append(self.value(ty, x))
        self.order = Order(*self.facts, linear=self.linear if copies is not None else None)
        self.task = array(d["output"])
        self.search = d.get("body", {}).get("op") == "search"
        self.fold = d.get("body", {}).get("op") == "fold"
        self.counter = self.fold and "cell" in d["body"]
        self.fill = self.task and "storage" in d["body"]
        self.slices = self.fill and "ranges" in d["body"]
        self.steps = "step" in d
        self.output = d["output"][2] if self.task else d["output"]
        self.reference = None
        self.range_only = (self.output == INT and not d["check"] and
                           "ensures" not in d and "ensures_each" not in d and "same_as" not in d)
        if d["check"]:
            post = "(λ b. b ≡ true)"
            actual = '(λ b. "std.Path.◌≡◌" {0} "std.Bool.Bool" b "std.Bool.true")'
        elif condition := valid(self.output) or machine_records.validity(self.records, self.output):
            post = f"({condition} {LO} {HI})"
            actual = f'("vox.Code.{condition}" {LO} {HI})'
        else:
            post = "(λ _. Unit {0})"
            actual = '(λ x. "Prim.Unit" {0})'

        self.safe = post
        self.clauses = {k: machine_contract.arguments(d[k]) for k in ("requires", "ensures") if k in d}
        # Compare the conclusion printed by the core checker, including
        # all implicit arguments and the result predicate.
        head = f'"vox.Code.{self.function}"'
        call = " ".join([specialize(self.function, self.parameters), *given, LO, HI, *self.arguments])
        compiled = " ".join([head, *self.parameters, *given, LO, HI, *self.arguments])
        def condition(key, *extras, checked=False):
            name = d[key]["name"]
            if checked:
                name = machine_parallel.run(name)
            types = machine_contract.arguments(d[key])
            fn = specialize(name, map(render, types))
            args = [*(p.value for p in d[key].get("given", ())), LO, HI, *self.arguments, *extras]
            text = " ".join([fn, *args])
            obj = " ".join([f'"vox.Code.{name}"', *map(core, types), *args])
            return f"({text})", f"({obj})"

        if "ensures" in d or "ensures_each" in d:
            # Bind the input arrays once. A worker's postcondition sees
            # its actual position, never the number of domains or grain.
            test, expected = condition("ensures_each", POSITION) if self.task else condition("ensures")
            self.rule = test
            post = f"(Contract.returns {post} {test})"
            returned = f'"vox.Code.Contract.returns" {core(self.output)} {actual} {expected}'
            actual = f"({returned})"
        if self.task or self.fold or self.search:
            source = d["body"]["length"]["args"][0]["slot"]
            self.buffer = next(x for p, x in zip(d["params"], self.inputs)
                               if p.get("slot") == source)
        if entry := d.get("entry"):
            # Input types and argument order agree by construction. Keep
            # the worker's actual predicate, including any postcondition.
            worker = Goal(entry.worker, target)
            predicate, exact = worker.cell
            self.plan = f"({call}) {predicate}"
            self.result = f"{entry.result_type} {self.plan}"
            ty = core(entry.worker["output"][2])
            self.expected = f'"vox.Code.{entry.result_type}" {ty} ({compiled}) {exact}'
        elif self.search:
            search = Search(d["body"]["operation"])
            self.criterion = search.marker if search.marker in d else None
            self.lookup = search.library
            self.plan = f"({call})"
            terms = (core(d["output"][2]) + " " if search is Search.ITEM else "") + f"({compiled})"
            theorem = "Correct"
            if self.criterion:
                criterion, head = condition(self.criterion, checked=True)
                theorem = "Verified"
                self.plan += " " + criterion
                terms += " " + head
            self.result = f"{self.lookup}.{theorem} {self.plan}"
            self.expected = f'"vox.Code.{self.lookup}.{theorem}" {terms}'
        elif self.fold:
            if "invariant" in d:
                inv, test = condition("invariant", checked=True)
            else:
                inv, test = "Fold.unrestricted", '"vox.Code.Fold.unrestricted"'
            self.plan = f"{LO} {HI} ({call}) {inv} {post}"
            theorem = "Iteration.Verified" if self.counter else "Fold.Verified"
            terms = f"{LO} {HI} ({compiled}) {test} {actual}"
            if self.steps:
                rule, clause = condition("step")
                theorem = "Iteration.WithSteps"
                self.plan += " " + rule
                terms += " " + clause
            self.result = f"{theorem} {self.plan}"
            self.expected = f'"vox.Code.{theorem}" {terms}'
        elif self.task:
            ty = core(self.output)
            mapping = d.get("mapping") if not d["check"] else None
            self.direct = d["body"]["op"] == "tabulate"
            # Retain the property of a successful cell for a caller that
            # discharges a guard. A parallel call also checks publication.
            if "ensures_each" in d:
                self.cell = f"(λ {POSITION}. {post})", f"(λ {POSITION}. {returned})"
            else:
                self.cell = f"(Direct.each {post})", f'("vox.Code.Direct.each" {ty} {actual})'
            if "same_as" in d:
                reference, ref_type = condition("same_as")
                relation = "agrees" if self.direct else "matches"
                predicate = f"(Reference.{relation} {reference} {post})"
                bounds = f" {LO} {HI}" if self.fill else ""
                self.reference = f"({call}) {reference}{bounds} {post}"
            elif self.direct:
                predicate, exact = self.cell
            elif mapping:
                predicate, exact = data_map.predicate(mapping, self.buffer.name)
            elif "ensures_each" in d:
                predicate = f"(λ {POSITION}. Parallel.ensures {post} ⊥)"
                exact = f'(λ {POSITION}. "vox.Code.Parallel.ensures" {ty} {actual} "Prim.⊥")'
            else:
                allow_error = d["task"]["failures"] and not d["check"]
                error = "(Unit {0})" if allow_error else "⊥"
                error_type = '("Prim.Unit" {0})' if allow_error else '"Prim.⊥"'
                predicate = f"(Parallel.result {post} {error})"
                exact = f'("vox.Code.Parallel.result" {ty} {actual} {error_type})'
            self.plan = f"({call}) {predicate}"
            self.dynamic = machine_pool.configured(d["task"])
            if "same_as" in d:
                if self.slices:
                    theorem = "AllSlices" if self.dynamic else "Slices"
                elif self.direct:
                    theorem = "Filled" if self.fill else "Equivalent"
                else:
                    theorem = "AllSettings" if self.dynamic else "Verified"
                self.result = f"Reference.{theorem} {self.reference}"
                self.expected = f'"vox.Code.Reference.{theorem}" {ty} ({compiled}) {ref_type}{bounds} {actual}'
            else:
                name = machine_parallel.law_name(dynamic=self.dynamic, direct=self.direct,
                                                 fill=self.fill, slices=self.slices)
                bounds = f" {LO} {HI}" if self.fill else ""
                self.store = f"({call}){bounds} {predicate}"
                self.result = f"{name} {self.store}"
                self.expected = f'"vox.Code.{name}" {ty} ({compiled}){bounds} {exact}'
        else:
            self.result = f"{call} {post}"
            self.expected = f"{compiled} {actual}"
        self.guard = None
        self.universal = d.get("requires", {}).get("universal", False)
        if "requires" in d:
            self.guard, expected = condition("requires")
            library = "Guard" if self.universal else "Contract"
            self.expected = f'"vox.Code.{library}.given" {expected} ({self.expected})'
            if self.universal:
                # A direct traversal and a dynamic request keep the callback
                # beside the length. A fixed parallel plan also carries its
                # worker count and grain before the callback.
                callback = 1 if self.direct or self.dynamic else 3
                self.point = f"(Guard.at ({call}).{callback} {predicate})"
            elif self.task or self.fold or self.search:
                self.test, _ = condition("requires", checked=True)

    @property
    def premises(self):
        """The inputs and bounds, without type parameters or library functions."""
        return self.types[len(self.parameters) + self.context:]

    def instance(self, key):
        return self.clauses[key]

    def given(self, proposition):
        if not self.guard:
            return proposition
        library = "Guard" if self.universal else "Contract"
        return f"{library}.given {self.guard} ({proposition})"

    def callback(self):
        if self.search:
            method = "Checks" if self.criterion else "Safe"
            return f"{self.lookup}.{method} {self.plan}"
        if self.fold:
            return ("Iteration.Checks " if self.steps else "Fold.Checks ") + self.plan
        if self.direct:
            return "Direct.Safe " + self.plan
        return ("Parallel.Worker " if self.dynamic else "Parallel.Safe ") + self.plan

    def parameter(self, name, ty):
        self.binders.append(name)
        self.types.append(f"({name} : {ty})")

    def premise(self, ty):
        name = indexed("h", len(self.binders))
        self.binders.append(name)
        self.types.append(ty)
        return name

    def less(self, a, b):
        proof = self.premise(f"Machine.Le {a} {b}")
        self.facts.append(Fact(a, b, proof))

    def value(self, ty, x):
        if record := machine_records.get(self.records, ty):
            return machine_records.Row.make(record, lambda f, t: self.value(t, f"({f} {x})"))
        if ty == INT:
            value = Term(x)
            self.less(LOW, value)
            self.less(value, HIGH)
            return value
        if option(ty):
            premise = self.premise(f"Choice.valid {LO} {HI} {x}") if ty[2] == INT else None
            self.options[x] = len(self.inputs), premise
            return Optional()
        if array(ty):
            length = Term(x + ".0")
            self.less(ORIGIN, length)
            self.less(length, LIMIT)
            cells = None
            if condition := valid(ty[2]) or machine_records.validity(self.records, ty[2]):
                cells = self.premise(f"((j : ℤ) (w : Machine.Index {length} j) → "
                                     f"{condition} {LO} {HI} ({x}.1 j w))")
            return Buffer(x, cells, option(ty[2]), machine_records.get(self.records, ty[2]))
        return x

    def cases(self):
        """Specialize only the outer option. Payloads remain arbitrary."""
        if not self.options:
            yield {}, self.inputs, self.order
            return
        for bits in product((False, True), repeat=len(self.options)):
            patterns, inputs, facts = {}, self.inputs.copy(), []
            for name, present in zip(self.options, bits, strict=True):
                pos, premise = self.options[name]
                patterns[name] = f"(some₀ {name})" if present else "none₀"
                if present:
                    x = Term(name) if premise else name
                    inputs[pos] = Optional(x)
                    if premise:
                        facts.extend(bounds(LOW, x, HIGH, premise))
            yield patterns, inputs, self.order.extend(*facts)

    def limit(self, x):
        if x not in self.limits:
            self.limits[x] = self.premise(f"{x} ≡ Digits.{digits.NAMES[x]}")
        return self.limits[x]

    def positive(self, terms):
        exact = {**self.anchors, certificate.ONE: 1}
        return digits.positive(terms, exact, self.limit)

    def linear(self, order, missing=None):
        return certificate.derive(order, self.anchors, self.positive, self.copies, missing)

    def refine(self, order, missing=None):
        if order.linear:
            # Specialization in this fragment uses only checked
            # equalities to the captured limits.
            return order
        relation = machine_limits.refine(order, self.anchors, missing)
        if not relation:
            return order
        a, b = relation
        # Independently validate the proposed hypothesis. Only the
        # captured limits and zero can acquire extra assumptions.
        if self.anchors[a.base] + a.offset > self.anchors[b.base] + b.offset:
            raise ValueError("unjustified machine limit hypothesis")
        if relation not in self.required:
            proof = self.premise(f"Machine.Le {a} {b}")
            self.required[relation] = Fact(a, b, proof)
        return order.extend(self.required[relation])

    def prove(self, order, a, b):
        proof = order.prove(a, b)
        if proof or order.linear:
            return proof
        return self.refine(order, (a, b)).prove(a, b)

    def at_integers(self, caller, values, order):
        """Apply this scalar theorem to a terminal call with integer arguments."""
        actual = dict(zip(self.inputs, values, strict=True))
        terms = {LO: LO, HI: HI, **dict(zip(self.arguments, map(str, values), strict=True))}
        for f in self.facts:
            # The formal arguments enter only through their lower and
            # upper bounds. The two target inequalities stay unchanged.
            proof = order.prove(actual.get(f.left, f.left), actual.get(f.right, f.right))
            if not proof:
                return None
            terms[f.proof] = proof
        for x, premise in self.limits.items():
            terms[premise] = caller.limit(x)
        # The caller has the same promises, under the same names.
        terms.update((x, x) for x in self.binders[:self.context])
        return "(" + " ".join([self.name, *(terms[b] for b in self.binders)]) + ")"

    def certify(self):
        count = self.order.prove(ORIGIN, self.buffer.length)
        if not count:
            raise ValueError("missing length bound for the input")
        base = self.finish(count)
        if self.universal:
            return f"Guard.prove {self.guard}.1 {self.point} ({self.result}) ({base}) {count}"
        return base

    def finish(self, count):
        if self.search:
            method = "verify" if self.criterion else "correct"
            return f"{self.lookup}.{method} {self.plan} {count}"
        if self.counter or self.steps or self.fill:
            low = self.order.prove(LOW, ORIGIN.shift(-1))
            upper = self.order.prove(self.buffer.length, HIGH)
            if not low or not upper:
                raise ValueError("missing loop bound")
            if self.fill:
                bounds = f"{low} {count} {upper}"
                method = "allSlices" if self.dynamic else "slices"
                if self.reference:
                    name = method if self.slices else "fill"
                    return f"Reference.{name} {self.reference} refl {bounds}"
                check = f"Parallel.{method}" if self.slices else "Fill.verify"
                return f"{check} {self.store} {bounds}"
            method = "check" if self.steps else "verify"
            return f"Iteration.{method} {self.plan} {low} {count} {upper}"
        if self.fold:
            return f"Fold.verify {self.plan} {count}"
        if self.direct:
            if self.reference:
                return f"Reference.replace {self.reference} refl {count}"
            return f"Direct.verify {self.plan} {count}"
        if self.dynamic:
            method = "everySetting"
            params = count
        else:
            method = "verify"
            positive = "(suc-le-suc zero-le)"
            params = f"{count} {positive} {positive}"
        if self.reference:
            return f"Reference.{method} {self.reference} refl {params}"
        return f"Parallel.{method} {self.plan} {params}"

    def statement(self, explicit=False, worker=False):
        types = self.types
        if explicit:
            # AnTT permits implicit arguments only in a declaration,
            # not inside a type synonym. Make them explicit in the goal.
            params = [f"({a} : Type 0)" for a in self.parameters]
            types = [*params, *types[len(params):]]
        if worker:
            obligation = (f"Guard.Cases {self.guard}.1 {self.point}"
                          if self.universal else self.given(self.callback()))
            types = [*types, obligation]
        return " →\n  ".join([*types, self.given(self.result)])

    def manual(self):
        name = self.function
        goal, declaration = "Goal_" + name, "proof_" + name
        level = 1 if self.parameters else 0
        signature = f"abbrev pub {goal} : Type {level}\n{goal} =\n  {self.statement(explicit=True)}"
        lhs = " ".join([declaration, *self.parameters, *self.binders])
        rhs = " ?"
        if self.task or self.fold or self.search:
            # Apply the same array theorem as in automatic proofs.
            # Leave the local obligations to the author.
            finish = "finish_" + name
            apply = " ".join([finish, *self.parameters, *self.binders])
            proof = self.certify()
            worker = ("(?, (λ i live x bounds. ?), (λ x bounds. ?))" if self.fold
                      else "(λ i live. ?)")
            if self.guard and not self.universal:
                proof = f"Checked.under {self.test} ({self.callback()}) ({self.result}) ({proof})"
                worker = "?"
            signature += (f"\n\npub {finish} : {self.statement(explicit=True, worker=True)}"
                          f"\n{apply} =\n  {proof}")
            rhs = f"\n  Code.{apply} {worker}"
        template = f"{declaration} : Code.{goal}\n{lhs} ={rhs}\n"
        return dict(goal=signature, template=template)

    def theorem(self, clauses):
        # A later path can add a proved limit premise to every clause.
        lines = [f"pub {self.name} : {self.statement()}"]
        head = specialize(self.name, self.parameters)
        for patterns, proof in clauses:
            lhs = " ".join([head, *(patterns.get(x, x) for x in self.binders)])
            lines.append(f"{lhs} =\n  {proof.lstrip()}")
        return "\n".join(line.rstrip() for line in "\n".join(lines).splitlines())
