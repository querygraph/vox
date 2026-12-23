"""Exact linear feasibility with an independently checkable explanation.

Maintain one slack s_i = right_i - left_i per bound. Slacks must
be nonnegative. Original variables are free. Keep nonbasic variables
at zero, so the constants are the current basic values. Pivot an
unsatisfied slack out of the basis using Bland's rule. A row that
cannot pivot supplies a positive combination of source inequalities.
"""
from fractions import Fraction
from math import ceil, floor, lcm

from machine_types import ZERO


def atoms(term, weight=1):
    if term.offset:
        yield None, weight * term.offset
    if term.tree:
        op, x, y = term.tree
        yield from atoms(x, weight)
        yield from atoms(y, weight if op == "plus" else -weight)
    elif term.base != ZERO:
        yield term.base, weight


def value(term, assignment):
    return sum(k if x is None else k * assignment[x] for x, k in atoms(term))


def adjust(row, x, delta):
    n = row.get(x, 0) + delta
    if n:
        row[x] = n
    else:
        row.pop(x, None)


def tableau(facts, anchors, variables):
    # Number slacks first, then free variables. Prefer changing a
    # cell or a scalar to growing an array for a counterexample.
    names = dict.fromkeys(reversed(variables))
    rows = {}
    for i, fact in enumerate(facts):
        row = {}
        for term, weight in ((fact.right, 1), (fact.left, -1)):
            for x, k in atoms(term, weight):
                if x is None:
                    adjust(row, None, k)
                elif x in anchors:
                    adjust(row, None, k * anchors[x])
                else:
                    names.setdefault(x, None)
                    adjust(row, x, k)
        rows[i] = row
    names = {x: i for i, x in enumerate(names, len(facts))}
    return names, {i: {names.get(x): n for x, n in row.items()} for i, row in rows.items()}


def pivot(rows, old, new):
    row = rows.pop(old)
    divisor = row.pop(new)
    scale = -divisor if divisor == 1 or divisor == -1 else Fraction(-1, divisor)
    row[old] = -1
    row = {x: n * scale for x, n in row.items()}
    for other in rows.values():
        factor = other.pop(new, None)
        if factor is not None:
            for x, k in row.items():
                adjust(other, x, k * factor)
    rows[new] = row


def contradiction(facts, old, row):
    # s_old + sum(-k * s_i) = a negative constant. Clear
    # denominators and keep the positive integer multipliers.
    scale = lcm(*(k.denominator for k in row.values()))
    weights = {facts[old]: scale}
    for i, k in row.items():
        if i is not None:
            adjust(weights, facts[i], int(-k * scale))
    # The proof lists its facts in this order. Use that of the source.
    return {fact: weights[fact] for fact in facts if fact in weights}


def shorten(rows, n, names, lengths):
    """Minimize the number of array elements for a diagnostic.

    Keep the feasible tableau. Add the cost as an ordinary row with
    no bound. Only slacks constrain movement. A free variable may enter
    from either direction and can never be selected to leave. Between
    such steps Bland's rule on the remaining slacks prevents cycling.
    """
    objective = n + len(names)
    cost = {}
    for name in lengths:
        j = names[name]
        for i, weight in rows.get(j, {j: 1}).items():
            adjust(cost, i, weight)
    rows[objective] = cost
    while True:
        move = min((i for i, k in cost.items() if i is not None and (i >= n or k < 0)),
                   default=None)
        if move is None:
            return
        direction = 1 if cost[move] < 0 else -1
        limits = ((Fraction(row.get(None, 0), -row[move] * direction), i)
                  for i, row in rows.items() if i < n and row.get(move, 0) * direction < 0)
        exit_at = min(limits, default=None)
        if exit_at is None:  # No finite minimum. Keep a feasible assignment.
            return
        pivot(rows, exit_at[1], move)


def integer_point(facts, anchors, names, rows):
    # Fractional feasibility neither proves nor refutes an integer goal.
    # Try nearby integer values, then check every original inequality.
    for nearest in (round, floor, ceil):
        values = anchors.copy()
        values.update((x, nearest(rows.get(i, {}).get(None, 0))) for x, i in names.items())
        if all(value(f.left, values) <= value(f.right, values) for f in facts):
            return values
    return None


def search(facts, anchors, variables=None, *, lengths=()):
    names, rows = tableau(facts, anchors, variables or ())
    n = len(facts)
    while True:
        bad = min((i for i, row in rows.items() if i < n and row.get(None, 0) < 0), default=None)
        if bad is None:
            break
        row = rows[bad]
        move = min((i for i, k in row.items() if i is not None and (i >= n or k > 0)),
                   default=None)
        if move is None:
            return contradiction(facts, bad, row), None
        pivot(rows, bad, move)
    if variables is None:
        return None, None
    original = integer_point(facts, anchors, names, rows)
    if lengths:
        shorten(rows, n, names, lengths)
        shorter = integer_point(facts, anchors, names, rows)
        if shorter and (not original or sum(shorter[x] - original[x] for x in lengths) < 0):
            return None, shorter
    return None, original
