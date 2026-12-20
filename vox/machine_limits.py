"""Specialize an order proof only when a relation between limits matters.

A target can have more room than the generic statement assumes.
A single extra edge suffices because the actual endpoints have
fixed distances from one another. The theorem will display it.
"""
from machine_order import Term


def distance(routes, x, y):
    if x == y:
        return 0
    if y in routes.get(x, {}):
        return routes[x][y][0]


def refine(order, anchors, missing=None):
    paths, cycle = order.paths
    if cycle:
        return None
    candidates = []
    for x, u in anchors.items():
        for y, v in anchors.items():
            if x == y:
                continue
            cost = distance(paths, y, x)
            if cost is not None and v > u + cost:
                # The branch asserts y <= x + cost, but the actual
                # target satisfies x <= y - (cost + 1).
                candidates.append((abs(cost + 1), x, y, -cost - 1))
            if missing:
                a, b = missing
                before = distance(paths, a.base, x)
                after = distance(paths, y, b.base)
                if before is None or after is None:
                    continue
                need = b.offset - a.offset - before - after
                if u <= v + need:
                    candidates.append((abs(need), x, y, need))
    if candidates:
        _, x, y, weight = min(candidates)
        return Term(x).shift(max(-weight, 0)), Term(y).shift(max(weight, 0))


def endpoint(order, anchors, term, upper):
    """Suggest a numeric bound for a value used in later expressions.

    Only reuse it after proving it. Keep abstract machine bounds
    out of the calculation so portable code stays generic.
    """
    from machine_linear import atoms
    from machine_types import LO, HI, CAP

    value = 0
    for x, weight in atoms(term):
        if x is None:
            value += weight
            continue
        larger = upper == (weight > 0)
        candidates = []
        for k, number in anchors.items():
            if k in (LO, HI, CAP):
                continue
            a, b = (x, k) if larger else (k, x)
            d = distance(order.paths[0], a, b)
            if d is not None:
                candidates.append(number + d if larger else number - d)
        if not candidates:
            return None
        value += weight * (min(candidates) if larger else max(candidates))
    return value
