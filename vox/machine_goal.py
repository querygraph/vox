"""State the checked contract for a machine function, including its inputs."""
from dataclasses import dataclass

from lower import indexed, parameters
import machine_limits
from machine_order import Term, Order, Fact
from machine_types import LO, HI, CAP, ZERO, INT, array, claim, render

LOW, HIGH, LIMIT, ORIGIN = map(Term, (LO, HI, CAP, ZERO))


@dataclass(frozen=True)
class Buffer:
    name: str
    cells: str | None

    @property
    def length(self):
        return Term(self.name + ".0")


def bounds(lo, x, hi, premise):
    return Fact(lo, x, premise + ".0"), Fact(x, hi, premise + ".1")


class Goal:
    def __init__(self, d, target):
        self.anchors = {LO: target["minimum"], HI: target["maximum"], ZERO: 0}
        self.required = {}
        self.function = d["name"]
        self.parameters = parameters(d)
        self.name = claim(d).removeprefix("Code.")
        self.types = [f"{{{a} : Type 0}}" for a in self.parameters]
        self.binders, self.arguments, self.facts, self.inputs = [], [], [], []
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
        self.order = Order(*self.facts)
        post = "(λ _. Unit {0})"
        if d["check"]:
            post = "(λ b. b ≡ true)"
        elif d["output"] == INT:
            post = f"(Machine.Fits {LO} {HI})"
        fn = " ".join([d["name"], LO, HI, *self.arguments, post])
        self.result = fn
        # Compare the conclusion printed by the core checker, including
        # all implicit arguments and the result predicate.
        if d["check"]:
            post = '(λ b. "std.Path.◌≡◌" {0} "std.Bool.Bool" b "std.Bool.true")'
        elif d["output"] == INT:
            post = f'("vox.Code.Machine.Fits" {LO} {HI})'
        else:
            post = '(λ x. "Prim.Unit" {0})'
        head = f'"vox.Code.{d["name"]}"'
        self.expected = " ".join([head, *self.parameters, LO, HI, *self.arguments, post])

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
        if ty == INT:
            value = Term(x)
            self.less(LOW, value)
            self.less(value, HIGH)
            return value
        if array(ty):
            length = Term(x + ".0")
            self.less(ORIGIN, length)
            self.less(length, LIMIT)
            cells = None
            if ty[2] == INT:
                cells = self.premise(f"((j : ℤ) (w : Machine.Index {length} j) → "
                                     f"Machine.Fits {LO} {HI} ({x}.1 j w))")
            return Buffer(x, cells)
        return x

    def refine(self, order, missing=None):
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
        return proof or self.refine(order, (a, b)).prove(a, b)

    def statement(self, explicit=False):
        types = self.types
        if explicit:
            # AnTT permits implicit arguments only in a declaration,
            # not inside a type synonym. Make them explicit in the goal.
            params = [f"({a} : Type 0)" for a in self.parameters]
            types = [*params, *types[len(params):]]
        return " →\n  ".join([*types, self.result])

    def manual(self):
        name = self.function
        goal, proof = "Goal_" + name, "proof_" + name
        level = 1 if self.parameters else 0
        signature = f"abbrev pub {goal} : Type {level}\n{goal} =\n  {self.statement(explicit=True)}"
        lhs = " ".join([proof, *self.parameters, *self.binders])
        template = f"{proof} : Code.{goal}\n{lhs} = ?\n"
        return dict(goal=signature, template=template)

    def theorem(self, proof):
        statement = self.statement()
        lhs = " ".join([self.name, *self.binders])
        text = f"pub {self.name} : {statement}\n{lhs} =\n  {proof.lstrip()}"
        return "\n".join(line.rstrip() for line in text.splitlines())
