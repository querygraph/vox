"""Difference constraints with small, replayable AnTT proof terms.

Keep the spelling of each successor and predecessor. Two opposite
steps cancel mathematically, but AnTT needs a path to transport the
inequality. Only the search algorithm can forget those steps.
"""
from dataclasses import dataclass, field
from functools import cached_property


@dataclass(frozen=True)
class Term:
    base: str
    steps: str = ""
    tree: tuple = field(default=(), compare=False, repr=False)

    @property
    def offset(self):
        return self.steps.count("+") - self.steps.count("-")

    def shift(self, amount):
        return Term(self.base, self.steps + shifts(amount), self.tree)

    def combine(self, op, other):
        if op not in ("plus", "minus"):
            raise ValueError(op)
        return Term(f"(Machine.{op} {self} {other})", tree=(op, self, other))

    def __str__(self):
        term = self.base
        for step in self.steps:
            name = "suc_ℤ" if step == "+" else "pred_ℤ"
            term = f"({name} {term})"
        return term


def shifts(amount):
    return "+" * amount if amount >= 0 else "-" * -amount


def compose(proofs):
    result = None
    for proof in proofs:
        if proof:
            result = f"(Machine.before {result} {proof})" if result else proof
    return result


def move(proof, steps):
    for step in steps:
        rule = "raise" if step == "+" else "lower"
        proof = f"(Machine.{rule} {proof})"
    return proof


def cancellations(term, *, reverse=False):
    steps = term.steps
    results = []
    while "+-" in steps or "-+" in steps:
        # Cancel the last reversal. The remaining outer shifts apply
        # to both sides of the path by monotonicity.
        i = max(steps.rfind("+-"), steps.rfind("-+"))
        rule = "pred" if steps[i] == "-" else "succ"
        head = Term(term.base, steps[:i])
        proof = f"(Machine.{'' if reverse else 'un'}{rule} {head})"
        results.append(move(proof, steps[i + 2:]))
        steps = steps[:i] + steps[i + 2:]
    return reversed(results) if reverse else results


def bridge(start, end):
    """An inequality between two shifts of the same origin."""
    if start == end:
        return
    if start.shift(1) == end:
        yield f"(Machine.step {start})"
        return
    if end.shift(-1) == start:
        yield f"(Machine.back {end})"
        return
    if start.base != end.base or start.offset > end.offset:
        raise ValueError("invalid order path")
    yield from cancellations(start)
    for i in range(start.offset, end.offset):
        if i < 0:
            yield f"(Machine.back {Term(start.base, shifts(i + 1))})"
        else:
            yield f"(Machine.step {Term(start.base, shifts(i))})"
    yield from cancellations(end, reverse=True)


@dataclass(frozen=True)
class Fact:
    left: Term
    right: Term
    proof: str

    @property
    def weight(self):
        return self.right.offset - self.left.offset


def replay(start, end, path):
    # Transport an edge x+a ≤ y+b to x+t ≤ y+t+(b-a).
    def chain(current):
        for fact in path:
            delta = current.offset - fact.left.offset
            yield from bridge(current, fact.left.shift(delta))
            yield move(fact.proof, shifts(delta))
            current = fact.right.shift(delta)
        yield from bridge(current, end)
    return compose(chain(start)) or f"(Machine.same {start})"


class Order:
    def __init__(self, *facts, linear=None):
        self.facts = facts
        self.linear = linear

    def extend(self, *facts):
        return Order(*self.facts, *facts, linear=self.linear)

    @cached_property
    def paths(self):
        # Keep a proof for the shortest path between base variables.
        # A negative cycle refutes the hypotheses of this entire branch.
        routes = {}
        for edge in self.facts:
            a, b = edge.left.base, edge.right.base
            routes.setdefault(a, {a: (0, ())})
            routes.setdefault(b, {b: (0, ())})
            if b not in routes[a] or routes[a][b][0] > edge.weight:
                routes[a][b] = (edge.weight, (edge,))
        for mid, tails in routes.items():
            for a, row in routes.items():
                if mid not in row:
                    continue
                cost, path = row[mid]
                for b, (extra, suffix) in tails.items():
                    if b not in row or cost + extra < row[b][0]:
                        if a == b:
                            return {}, (a, path + suffix)
                        row[b] = (cost + extra, path + suffix)
        return routes, None

    def contradiction(self):
        cycle = self.paths[1]
        if cycle:
            var, route = cycle
            x = Term(var)
            proof = replay(x.shift(1), x, route)
            return f"(Machine.impossible {{x = {x}}} {proof})"
        if self.linear:
            return self.linear(self)

    def prove(self, a, b):
        if a.base == b.base and a.offset <= b.offset:
            return replay(a, b, ())
        for edge in self.facts:
            if edge.left == a and edge.right == b:
                return edge.proof
        route = self.paths[0].get(a.base, {}).get(b.base)
        if route and route[0] <= b.offset - a.offset:
            return replay(a, b, route[1])
        if self.paths[1]:
            return self.contradiction()
        if self.linear:
            return self.linear(self, (a, b))
