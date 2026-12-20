"""Find a small concrete assignment to a failed order implication.

Search uses mathematical integers. It is never a proof. The caller
must still replay a proposed assignment against the captured function.
"""
from machine_goal import LOW, HIGH, LIMIT, ORIGIN, Buffer
import machine_linear
from machine_order import Fact, Term
from machine_parallel import POSITION


def distances(edges):
    # Each edge (x, y, k) asserts x <= y + k. Reachability from
    # zero gives lower bounds on all anchored variables. A final
    # relaxation detects inconsistent bounds for this target.
    best = {ORIGIN.base: 0}
    names = {v for x, y, _ in edges for v in (x, y)}
    for _ in names:
        changed = False
        for x, y, k in edges:
            if x not in best:
                continue
            new = best[x] + k
            if y not in best or best[y] > new:
                best[y] = new
                changed = True
        if not changed:
            return best if len(best) == len(names) else None
    return None


def valuation(target, order, missing, variables):
    edges = [(f.left.base, f.right.base, f.weight) for f in order.facts]
    if missing:
        a, b = missing
        # Refute a <= b by requiring b+1 <= a.
        edges.append((b.base, a.base, a.offset - b.offset - 1))

    def fix(x, n):
        edges.extend([(x, ORIGIN.base, n), (ORIGIN.base, x, -n)])

    fix(LOW.base, target["minimum"])
    fix(HIGH.base, target["maximum"])
    fix(LIMIT.base, target["arrayLimit"])
    for x in variables:
        lower = distances(edges)
        if not lower:
            return None
        upper = distances([(y, a, k) for a, y, k in edges])
        if not upper or x not in lower or x not in upper:
            return None
        # Fix lengths first so an empty or singleton array wins over
        # a huge witness. Then choose scalar values as close to zero
        # as the remaining constraints permit.
        fix(x, max(-lower[x], min(0, upper[x])))
    values = distances(edges)
    if values:
        return {x: -k for x, k in values.items()}


def inputs(target, goal, path, missing):
    buffers = [x for x in goal.inputs if isinstance(x, Buffer)]
    integers = [x for x in goal.inputs if isinstance(x, Term)]
    variables = [a.length.base for a in buffers] + [x.base for x in integers]
    if goal.task:
        variables.append(POSITION)
    variables.extend(c.value.base for c in path.cells if isinstance(c.value, Term))
    if path.order.linear:
        facts = path.order.facts
        if missing:
            a, b = missing
            facts = (*facts, Fact(b.shift(1), a, ""))
        _, values = machine_linear.search(facts, goal.anchors, variables)
    else:
        values = valuation(target, path.order, missing, variables)
    if not values:
        return None

    def scalar(x):
        if isinstance(x, Term):
            return machine_linear.value(x, values)
        return (path.bit(x) or (False, None))[0]

    contents = {a.name: {} for a in buffers}
    for cell in path.cells:
        a, x, index = cell.array, cell.value, scalar(cell.index)
        if not 0 <= index < scalar(a.length):
            return None
        if contents[a.name].setdefault(index, scalar(x)) != scalar(x):
            return None

    def argument(x):
        if not isinstance(x, Buffer):
            return scalar(x)
        default = 0 if x.cells else False
        cells = [dict(index=i, value=v) for i, v in sorted(contents[x.name].items()) if v != default]
        return dict(length=scalar(x.length), default=default, cells=cells)

    return [argument(x) for x in goal.inputs], values.get(POSITION)
