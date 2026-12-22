"""Find a small concrete assignment to a failed order implication.

Search uses mathematical integers. It is never a proof. The caller
must still replay a proposed assignment against the captured function.
"""
from machine_goal import Optional, LOW, HIGH, LIMIT, ORIGIN, Buffer
import machine_linear
from machine_records import Row
from machine_types import POSITION, INT
from machine_order import Fact, Term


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


def inputs(target, goal, args, path, missing):
    buffers = [x for x in args if isinstance(x, Buffer)]
    scalars = (x.value if isinstance(x, Optional) else x for x in args)
    integers = [x for a in scalars for x in (a.values if isinstance(a, Row) else (a,))
                if isinstance(x, Term)]
    lengths = [a.length.base for a in buffers]
    variables = lengths + [x.base for x in integers]
    if goal.task:
        # A native replay allocates both the input and the result.
        lengths.append(goal.buffer.length.base)
    if goal.task or goal.search:
        variables.append(POSITION)
    variables.extend(t.base for c in path.cells for _, t in c.fields if isinstance(t, Term))

    def solve(order):
        if not order.linear:
            return valuation(target, order, missing, variables)
        facts = order.facts
        if missing:
            a, b = missing
            facts = (*facts, Fact(b.shift(1), a, ""))
        return machine_linear.search(facts, goal.anchors, variables, lengths=lengths)[1]

    order = path.order
    values = solve(order)

    def scalar(x):
        if isinstance(x, Term):
            return machine_linear.value(x, values)
        return (path.bit(x) or (False, None))[0]

    def option(x):
        return dict(tag="None") if x is None else dict(tag="Some", value=scalar(x))

    def argument(x):
        if isinstance(x, Row):
            return x.literal(scalar)
        if isinstance(x, Optional):
            return option(x.value)
        if not isinstance(x, Buffer):
            return scalar(x)
        if x.record:
            blank = Row.make(x.record, lambda f, ty: 0 if ty == INT else False)
            default = blank.literal(lambda v: v)
        else:
            default = option(None) if x.optional else (0 if x.cells else False)
        cells = [dict(index=i, value=v) for i, v in sorted(contents[x.name].items()) if v != default]
        return dict(length=scalar(x.length), default=default, cells=cells)

    # A minimum-length assignment can put two different observed values
    # at the same index. Separate this pair and solve again. Each retry
    # permanently rules out a new collision, so there is no search tree.
    # This greedy choice can miss an example. Only replay can confirm one.
    while values:
        contents = {a.name: {} for a in buffers}
        positions = {}
        for cell in path.cells:
            a, x, index = cell.array, cell.value, scalar(cell.index)
            if not 0 <= index < scalar(a.length):
                return None
            result = option(x) if a.optional else argument(x)
            previous = positions.setdefault((a.name, index), cell.index)
            if contents[a.name].setdefault(index, result) != result:
                break
        else:
            return [argument(x) for x in args], values.get(POSITION)
        for i, j in ((previous, cell.index), (cell.index, previous)):
            trial = order.extend(Fact(i.shift(1), j, ""))
            values = solve(trial)
            if values:
                order = trial
                break
    return None
