"""Assumptions along one execution path. Reconcile reads from an
immutable buffer only when the actual indices are provably equal.
"""
from dataclasses import dataclass
from itertools import combinations

from machine_goal import Buffer, LOW, HIGH, bounds
from machine_order import Fact, Order, Term


@dataclass(frozen=True)
class Read:
    array: Buffer
    index: Term
    valid: str

    @property
    def value(self):
        cell = f"({self.array.name}.1 {self.index} {self.valid})"
        return Term(cell) if self.array.cells else cell

    def equality(self, other, order):
        if self.array != other.array:
            return None
        i, j = self.index, other.index
        left, right = order.prove(i, j), order.prove(j, i)
        if left and right:
            return (f"(Machine.sameCell {self.array.name} {i} {j} "
                    f"{self.valid} {other.valid} {left} {right})")


@dataclass(frozen=True)
class Branch:
    order: Order
    bits: dict
    cells: tuple = ()

    def extend(self, *facts):
        return Branch(self.order.extend(*facts), self.bits, self.cells).reconcile()

    def read(self, array, index, valid):
        entry = Read(array, index, valid)
        value = entry.value
        order = self.order
        if array.cells:
            premise = f"({array.cells} {index} {valid})"
            order = order.extend(*bounds(LOW, value, HIGH, premise))
        return value, Branch(order, self.bits, (*self.cells, entry)).reconcile()

    def reconcile(self):
        # An equality can be established *after* the reads. A newly
        # established pair can itself be the indices in a later pair.
        if len(self.cells) < 2:
            return self
        order = self.order
        pending = [(a, b) for a, b in combinations(self.cells, 2)
                   if a.array.cells and a.array == b.array]
        while pending and not order.contradiction():
            todo, pending = pending, []
            learned = []
            for a, b in todo:
                if order.prove(a.value, b.value) and order.prove(b.value, a.value):
                    continue
                eq = a.equality(b, order)
                if eq:
                    learned.append(Fact(a.value, b.value, f"(Machine.via {eq})"))
                    learned.append(Fact(b.value, a.value, f"(Machine.reverse {eq})"))
                else:
                    pending.append((a, b))
            if not learned:
                break
            order = order.extend(*learned)
        return Branch(order, self.bits, self.cells)

    def record(self, name, value, proof):
        return Branch(self.order, {**self.bits, name: (value, proof)}, self.cells)

    def bit(self, name):
        if name in self.bits:
            return self.bits[name]
        target = next((cell for cell in self.cells if cell.value == name), None)
        if target:
            for cell in self.cells:
                if cell.value in self.bits:
                    eq = cell.equality(target, self.order)
                    if eq:
                        value, proof = self.bits[cell.value]
                        return value, f"(Machine.transportBit {eq} {proof})"

    def contradiction(self):
        impossible = self.order.contradiction()
        if impossible:
            return impossible
        # Opposite Boolean observations may become contradictory only
        # after a comparison proves the indices equal.
        for a, b in combinations((c for c in self.cells if c.value in self.bits), 2):
            x, p = self.bits[a.value]
            y, q = self.bits[b.value]
            if x != y:
                eq = a.equality(b, self.order)
                if eq:
                    h = f"(Machine.transportBit {eq} {p})"
                    u, v = (q, h) if x else (h, q)
                    return f"(Machine.conflict {u} {v})"
