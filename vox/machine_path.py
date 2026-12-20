"""Assumptions along one execution path. Reconcile reads from an
immutable buffer only when the actual indices are provably equal.
"""
from dataclasses import dataclass
from itertools import combinations

from machine_goal import Buffer, LOW, HIGH, Optional, bounds
from machine_order import Fact, Order, Term


@dataclass(frozen=True)
class Read:
    array: Buffer
    index: Term
    valid: str
    tag: str | None = None
    payload: str | None = None

    @property
    def value(self):
        if self.array.optional:
            if self.payload is None:
                return None
            cell = self.payload
        else:
            cell = f"({self.array.name}.1 {self.index} {self.valid})"
        return Term(cell) if self.array.cells else cell

    def same_cell(self, other, order):
        if self.array != other.array:
            return None
        i, j = self.index, other.index
        left, right = order.prove(i, j), order.prove(j, i)
        if left and right:
            return (f"(Machine.sameCell {self.array.name} {i} {j} "
                    f"{self.valid} {other.valid} {left} {right})")

    def equality(self, other, order):
        eq = self.same_cell(other, order)
        if not eq or not self.array.optional:
            return eq
        if self.payload and other.payload:
            return f"(Choice.agree {eq} {self.tag} {other.tag})"


@dataclass(frozen=True)
class Branch:
    order: Order
    bits: dict
    cells: tuple = ()

    def extend(self, *facts):
        return Branch(self.order.extend(*facts), self.bits, self.cells).reconcile()

    def read(self, array, index, valid, *, tag=None, payload=None):
        if array.optional != (tag is not None):
            raise ValueError("option reads need a tag equation")
        entry = Read(array, index, valid, tag, payload)
        value = entry.value
        order = self.order
        if array.cells and value is not None:
            premise = f"({array.cells} {index} {valid})"
            if tag:
                premise = f"(Choice.bounded {premise} {tag})"
            order = order.extend(*bounds(LOW, value, HIGH, premise))
        result = Optional(value) if array.optional else value
        return result, Branch(order, self.bits, (*self.cells, entry)).reconcile()

    def reconcile(self):
        # An equality can be established *after* the reads. A newly
        # established pair can itself be the indices in a later pair.
        if len(self.cells) < 2:
            return self
        order = self.order
        pending = [(a, b) for a, b in combinations(self.cells, 2)
                   if a.array.cells and a.array == b.array and a.value is not None and b.value is not None]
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
        # Proving equality of indices can also identify different tags.
        for a, b in combinations((c for c in self.cells if c.tag), 2):
            if (a.payload is None) != (b.payload is None):
                empty, full = (a, b) if a.payload is None else (b, a)
                eq = empty.same_cell(full, self.order)
                if eq:
                    return f"(Choice.different {eq} {empty.tag} {full.tag})"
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
