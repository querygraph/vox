"""Generate the three proof obligations for an immutable left fold."""
from machine_goal import LOW, HIGH, ORIGIN, bounds
from machine_order import Fact, Term
from machine_types import POSITION


def prove(solver, e, env, path, result):
    _, seed, step = e.args
    length = solver.goal.buffer.length
    inv = solver.fn.get("invariant")
    change = solver.fn.get("step")
    x, i = Term("acc₀"), Term(POSITION)

    def test(count, value, p, success):
        if not inv:
            return success(True, p)
        return solver.call(inv["name"], [*solver.arguments, count, value], p, success)

    def holds(count, expr):
        def establish(value, p):
            safe = solver.fits(expr.source, p, value)

            def check(ok, branch):
                label = "the loop invariant " + inv["name"] if inv else "a valid prefix"
                return solver.truth(ok, branch, e.source, label, solver.leaf)
            preserved = f"({safe}, {test(count, value, p, check)})"
            if not change or expr is seed:
                return preserved

            def moved(ok, branch):
                label = "step predicate " + change["name"]
                return solver.truth(ok, branch, e.source, label, solver.leaf)
            proof = solver.call(change["name"], [*solver.arguments, i, x, value], p, moved)
            return f"({preserved}, {proof})"
        return establish

    def assuming(count, p, then):
        def accept(ok, branch):
            return solver.choose(ok, branch, then, lambda _: solver.leaf("tt"))
        return test(count, x, p, accept)

    solver.fold_phase = "initial value"
    start = solver.eval(seed, env, path, holds(ORIGIN, seed))

    # For the induction step we know only the bound and the invariant,
    # never a concrete value from a particular execution.
    fit = path.extend(*bounds(LOW, x, HIGH, "fit₀"))
    live = fit.extend(Fact(ORIGIN, i, "live₀.0"), Fact(i.shift(1), length, "live₀.1"))
    inner = {**env, e.source["index"]["slot"]: i, e.source["accumulator"]["slot"]: x}
    solver.fold_phase = "induction step"
    body = assuming(i, live, lambda p: solver.eval(step, inner, p, holds(i.shift(1), step)))

    solver.fold_phase = "return value"
    end = assuming(length, fit, lambda p: result(x, p))
    solver.fold_phase = None
    return (f"{solver.goal.certify()} ({start}, "
            f"(λ {i} live₀ {x} fit₀. {body}), (λ {x} fit₀. {end}))")


# An arbitrary accumulator need not be reachable. Search again
# from the seed, specializing the length only in this diagnostic.
# A successful trial never contributes a proof.
TRIAL_LENGTHS = range(3)


def witness(solver):
    from derive import Budget
    from diagnostics import Issue
    from machine_certificate import Large
    from machine_goal import Goal
    from machine_path import Branch

    fn = solver.fn
    for n in TRIAL_LENGTHS:
        trial = type(solver)(solver.module, Budget(solver.copies))
        trial.fn = fn
        trial.goal = Goal(fn, solver.module.target, copies=solver.goal.copies)
        for _, args, order in trial.goal.cases():
            if args != solver.arguments:
                continue
            trial.arguments = args
            a, b = trial.goal.buffer.length, ORIGIN.shift(n)
            path = Branch(order.extend(Fact(a, b, trial.fresh()), Fact(b, a, trial.fresh())), {})

            try:
                if not path.contradiction():
                    replay(trial, args, n, path)
            except Issue as problem:
                if problem.code == "V110":
                    return problem
            except Large:
                pass
            break
    return None


def replay(solver, args, n, path):
    """Collect the states at each visit. Finish a symbolic computation
    before starting the next, keeping the stack local to one expression.
    """
    fn, e = solver.module.functions[solver.fn["name"]]
    _, seed, step = e.args
    env = {p["slot"]: x for p, x in zip(fn["params"], args, strict=True) if p["op"] == "bind"}

    def outcomes(expr, bindings, p):
        found = []

        def save(value, branch):
            found.append((value, branch))
            return solver.leaf("tt")

        solver.eval(expr, bindings, p, save)
        return found

    def checked(key, state, p):
        if key not in fn:
            return [p]
        paths = []

        def accept(branch):
            paths.append(branch)
            return solver.leaf("tt")

        def reject(branch):
            if key == "requires":
                return solver.leaf("tt")
            solver.fail(e.source, branch, key + " " + fn[key]["name"])

        def test(ok, branch):
            return solver.choose(ok, branch, accept, reject)

        solver.call(fn[key]["name"], [*args, *state], p, test)
        return paths

    states = [item for p in checked("requires", [], path) for item in outcomes(seed, env, p)]
    for j in range(n + 1):
        position = ORIGIN.shift(j)
        following = []
        for value, p in states:
            for current in checked("invariant", [position, value], p):
                if j == n:
                    solver.result(value, current)
                    continue
                inner = {**env, e.source["index"]["slot"]: position,
                         e.source["accumulator"]["slot"]: value}
                for after, branch in outcomes(step, inner, current):
                    for q in checked("step", [position, value, after], branch):
                        following.append((after, q))
        states = following
