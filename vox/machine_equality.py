"""Equality proofs for a single direct and parallel result on one path."""
from machine_goal import Optional
from machine_order import Term


def counter_bits(path, left, right):
    # Prefer opposite values where a bit has not yet been tested.
    # The trial assignment only goes to the counterexample evaluator.
    for x, y in ((left, right), (right, left)):
        if not isinstance(x, bool) and not path.bit(x):
            bit = y if isinstance(y, bool) else (path.bit(y) or (False,))[0]
            path = path.record(x, not bit, None)
    return path


def equality(goal, path, left, right, fail):
    if isinstance(left, Optional):
        if left.value is None and right.value is None:
            return "refl"
        if left.value is None or right.value is None:
            fail(path)
        inner = equality(goal, path, left.value, right.value, fail)
        return f"(Reference.present {inner})"

    if isinstance(left, Term):
        def bound(a, b):
            proof = goal.prove(path.order, a, b)
            if not proof:
                fail(path, (a, b))
            return proof
        return f"(Machine.antisymmetric {bound(left, right)} {bound(right, left)})"

    proof = path.same_bit(left, right)
    if not proof:
        fail(counter_bits(path, left, right))
    return proof
