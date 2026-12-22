"""Assumptions along one execution path. Reconcile reads from an
immutable buffer only when the actual indices are provably equal.
"""
from dataclasses import dataclass, replace
from functools import cached_property
from itertools import combinations

from machine_goal import Buffer, LOW, HIGH, Optional, bounds
from machine_order import Fact, Order, Term
from machine_records import Row
from machine_types import INT


@dataclass(frozen=True)
class Read:
    array: Buffer
    index: Term
    valid: str
    tag: str | None = None
    payload: str | None = None

    @cached_property
    def value(self):
        if self.array.optional:
            if self.payload is None:
                return None
            cell = self.payload
        else:
            cell = f"({self.array.name}.1 {self.index} {self.valid})"
        if self.array.record:
            def part(f, ty):
                result = f"({f} {cell})"
                return Term(result) if ty == INT else result
            return Row.make(self.array.record, part)
        return Term(cell) if self.array.cells else cell

    @cached_property
    def fields(self):
        if isinstance(self.value, Row):
            return tuple(self.value.components())
        return () if self.value is None else ((None, self.value),)

    def bounds(self):
        integers = [t for _, t in self.fields if isinstance(t, Term)]
        if not integers:
            return
        premise = f"({self.array.cells} {self.index} {self.valid})"
        if self.tag:
            premise = f"(Choice.bounded {premise} {self.tag})"
        # AnTT numbers the fields of a product from zero. One
        # integer has a Fits proof directly, with no outer product.
        for i, value in enumerate(integers):
            proof = premise if len(integers) == 1 else f"{premise}.{i}"
            yield from bounds(LOW, value, HIGH, proof)

    def same_cell(self, other, order):
        if self.array != other.array:
            return None
        i, j = self.index, other.index
        left, right = order.prove(i, j), order.prove(j, i)
        if left and right:
            return (f"(Machine.sameCell {self.array.name} {i} {j} "
                    f"{self.valid} {other.valid} {left} {right})")

    def equality(self, other, order, field=None):
        eq = self.same_cell(other, order)
        if eq and field:
            return f"(ap₀ {field} {eq})"
        if not eq or not self.array.optional:
            return eq
        if self.payload and other.payload:
            return f"(Choice.agree {eq} {self.tag} {other.tag})"


@dataclass(frozen=True)
class Branch:
    order: Order
    bits: dict
    cells: tuple = ()
    # The results of promised calls so far. Equal calls share one.
    calls: tuple = ()

    def extend(self, *facts):
        return replace(self, order=self.order.extend(*facts)).reconcile()

    def answer(self, key):
        return next((found for call, found in self.calls if call == key), None)

    def remember(self, key, found):
        return replace(self, calls=(*self.calls, (key, found)))

    def read(self, array, index, valid, *, tag=None, payload=None):
        if array.optional != (tag is not None):
            raise ValueError("option reads need a tag equation")
        entry = Read(array, index, valid, tag, payload)
        value = entry.value
        facts = tuple(entry.bounds())
        order = self.order.extend(*facts) if facts else self.order
        result = Optional(value) if array.optional else value
        return result, replace(self, order=order, cells=(*self.cells, entry)).reconcile()

    def reconcile(self):
        # An equality can be established *after* the reads. A newly
        # established pair can itself be the indices in a later pair.
        if len(self.cells) < 2:
            return self
        order = self.order
        pending = [(a, b, field, x, y) for a, b in combinations(self.cells, 2)
                   if a.array.cells and a.array == b.array and a.fields and b.fields
                   for (field, x), (_, y) in zip(a.fields, b.fields, strict=True)
                   if isinstance(x, Term)]
        while pending and not order.contradiction():
            todo, pending = pending, []
            learned = []
            for a, b, field, x, y in todo:
                if order.prove(x, y) and order.prove(y, x):
                    continue
                eq = a.equality(b, order, field)
                if eq:
                    learned.append(Fact(x, y, f"(Machine.via {eq})"))
                    learned.append(Fact(y, x, f"(Machine.reverse {eq})"))
                else:
                    pending.append((a, b, field, x, y))
            if not learned:
                break
            order = order.extend(*learned)
        return replace(self, order=order)

    def record(self, name, value, proof):
        return replace(self, bits={**self.bits, name: (value, proof)})

    def observations(self):
        for cell in self.cells:
            for field, value in cell.fields:
                if value in self.bits:
                    yield cell, field, self.bits[value]

    def same_bit(self, left, right):
        # The index proofs of two reads need not be syntactically equal.
        if left == right:
            return "refl"
        for x in self.cells:
            for field, value in x.fields:
                if value != left:
                    continue
                for y in self.cells:
                    if (field, right) in y.fields and (eq := x.equality(y, self.order, field)):
                        return eq
        a, b = (self.bit(v) if not isinstance(v, bool) else (v, "refl") for v in (left, right))
        if a and b and a[0] == b[0]:
            return f"(Reference.same {a[1]} {b[1]})"

    def bit(self, name):
        if name in self.bits:
            return self.bits[name]
        for target in self.cells:
            for field, term in target.fields:
                if term != name:
                    continue
                for cell, source, (value, proof) in self.observations():
                    if field == source and (eq := cell.equality(target, self.order, field)):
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
        for (a, f, (x, p)), (b, g, (y, q)) in combinations(self.observations(), 2):
            if f == g and x != y:
                eq = a.equality(b, self.order, f)
                if eq:
                    h = f"(Machine.transportBit {eq} {p})"
                    u, v = (q, h) if x else (h, q)
                    return f"(Machine.conflict {u} {v})"
