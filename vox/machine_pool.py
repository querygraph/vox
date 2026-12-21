"""Isolate the scheduler parameters and preserve their caller-side identities."""
from diagnostics import Issue
from data_shapes import terms
from machine_types import INT

POOL = ["capability", "Aurox.Parallel.pool"]


def contains(node):
    if isinstance(node, dict):
        return any(map(contains, node.values()))
    if isinstance(node, list):
        return node == POOL or any(map(contains, node))
    return False


def handle(file, d):
    """Typecheck against the original interface before erasing a pool slot.

    Retain the identity and location of the handle for the scheduler.
    Never treat its native contents as an algebraic or arithmetic input.
    """
    def fail(node):
        raise Issue(file, node["span"], "V201", "unsupported",
                    "pass a single first pool parameter directly as ~pool to Parallel.init or Scheduler.map")

    body = d.get("body", {})
    pool = body.get("pool")
    if not pool:
        if contains(d):
            fail(d)
        return d
    if ((body["op"] != "init" and "ranges" not in body) or not d.get("params") or d["inputs"][0] != POOL
            or d["recursive"] or d["params"][0]["op"] != "bind"):
        fail(d)
    handle = d["params"][0]
    if (pool["op"] != "var" or pool["slot"] != handle["slot"]
            or pool["type"] != POOL or handle["type"] != POOL):
        fail(pool)
    marker = dict(parameter=0, name=handle["name"], slot=handle["slot"], span=pool["span"])
    clean = dict(d, inputs=d["inputs"][1:], params=d["params"][1:], body=dict(body, pool=marker))
    if contains(clean):
        fail(body)
    return clean


def configured(call):
    return isinstance(call.get("jobs"), dict) and "parameter" in call["jobs"]


def prepare(file, declaration):
    """Scheduling arguments have names, positions and lifetimes, but no worker use."""
    d = handle(file, declaration)
    e = d.get("body", {})
    labels = d.get("scheduleLabels")
    if not labels and (e.get("op") != "init" or
                       all(type(e[k]) is int for k in ("jobs", "grain"))):
        return d

    def fail(node):
        raise Issue(file, node["span"], "V201", "unsupported",
                    "pass ~jobs and ~grain directly from the first two labelled parameters "
                    "after any pool, without capturing them")

    start = int("pool" in e)
    expected = [None] * len(declaration["inputs"])
    expected[start:start + 2] = ["jobs", "grain"]
    if (e.get("op") != "init" or d["recursive"] or labels != expected
            or len(d["params"]) < 3 or d["inputs"][:2] != [INT, INT]):
        fail(d)
    sites, slots = {}, set()
    for n, key in enumerate(("jobs", "grain")):
        arg, param = e[key], d["params"][n]
        if (not isinstance(arg, dict) or arg["op"] != "var" or arg["type"] != INT
                or param["op"] != "bind" or param["type"] != INT
                or param["slot"] != arg["slot"] or param["slot"] in slots):
            fail(arg if isinstance(arg, dict) else e)
        slots.add(param["slot"])
        sites[key] = dict(parameter=start + n, name=param["name"], slot=param["slot"], span=arg["span"])
    for item in terms([e["length"], e["body"]]):
        if item["op"] == "var" and item["slot"] in slots:
            fail(item)
    return dict(d, params=d["params"][2:], inputs=d["inputs"][2:], body=dict(e, **sites))


def public(task):
    """Expose the original argument numbers, including scheduling parameters."""
    offset = int("pool" in task) + 2 * int(configured(task))
    if not offset:
        return task
    captured = [dict(c, parameter=c["parameter"] + offset) for c in task["captures"]]
    return dict(task, lengthParameter=task["lengthParameter"] + offset, captures=captured)
