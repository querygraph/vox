"""Explore small concrete executions independently of the AnTT trace proof."""
from model import evaluate

# Each active worker is either ready to claim or owns [next,stop).
# Retired workers disappear. Sorting quotients out worker renamings.
READY = (0, 0)


def explore(program, n, grain, jobs):
    chunks = evaluate(program, program["chunks"], [grain, n])
    p = min(chunks, jobs)
    if p <= 1:
        return 1, False
    stack = [(0, (READY,) * p, frozenset())]
    seen = set()
    delayed = completed = False
    while stack:
        state = stack.pop()
        if state in seen:
            continue
        seen.add(state)
        cursor, workers, written = state
        retired = p - len(workers)
        if retired != max(0, cursor - chunks):
            raise ValueError("retired count disagrees with cursor")
        if not workers:
            if written != set(range(n)):
                raise ValueError("missing writes at join")
            completed = True
        if retired == p - 1 and 0 not in written and n - 1 in written:
            delayed = True
        for worker in set(workers):
            others = list(workers)
            others.remove(worker)
            k, done = cursor, written
            if worker == READY:
                k += 1
                if cursor < chunks:
                    bounds = evaluate(program, program["range"], [grain, n, cursor])
                    others.append(tuple(bounds))
            else:
                i, end = worker
                if i in written or not 0 <= i < end <= n:
                    raise ValueError("duplicate or out-of-range store")
                done = written | {i}
                others.append(READY if i + 1 == end else (i + 1, end))
            stack.append((k, tuple(sorted(others)), done))
    if not completed:
        raise ValueError("no complete schedule")
    return len(seen), delayed


def check(program):
    runs = [explore(program, n, grain, jobs) for n in range(8)
            for grain in (1, 2, 3, program["maximum"]) for jobs in (1, 2, 3, 8)]
    delayed = sum(late for _, late in runs)
    if not delayed:
        raise ValueError("never observed a delayed first writer")
    return dict(cases=len(runs), states=sum(count for count, _ in runs), delayed=delayed)
