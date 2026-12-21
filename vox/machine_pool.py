"""Isolate a single, caller-owned scheduling capability from ordinary values."""
from diagnostics import Issue

POOL = ["capability", "Aurox.Parallel.pool"]


def contains(node):
    if isinstance(node, dict):
        return any(map(contains, node.values()))
    if isinstance(node, list):
        return node == POOL or any(map(contains, node))
    return False


def prepare(file, d):
    """Typecheck against the original interface before erasing a pool slot.

    Retain the identity and location of the handle for the scheduler.
    Never treat its native contents as an algebraic or arithmetic input.
    """
    def fail(node):
        raise Issue(file, node["span"], "V201", "unsupported",
                    "pass a single first pool parameter directly as ~pool to Parallel.init")

    body = d.get("body", {})
    pool = body.get("pool")
    if not pool:
        if contains(d):
            fail(d)
        return d
    if (body["op"] != "init" or not d.get("params") or d["inputs"][0] != POOL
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


def public(task):
    """The pool is argument zero at the native boundary only."""
    if "pool" not in task:
        return task
    captured = [dict(c, parameter=c["parameter"] + 1) for c in task["captures"]]
    return dict(task, lengthParameter=task["lengthParameter"] + 1, captures=captured)
