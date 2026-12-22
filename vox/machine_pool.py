"""Isolate the scheduler parameters and preserve their caller-side identities."""
from diagnostics import Issue
from data_shapes import terms
from machine_types import INT, optional_array

POOL = ["capability", "Aurox.Parallel.pool"]


def contains(node):
    if isinstance(node, dict):
        return any(map(contains, node.values()))
    if isinstance(node, list):
        return node == POOL or any(map(contains, node))
    return False


def accepted_call(body):
    """A pool may reach a guarded worker only through Some (f pool ...).

    Inspect just the route of the capability here. machine_entry checks
    both branches, both declarations and all the data arguments.
    """
    if body["op"] == "if":
        _, yes, _ = body["args"]
        if (yes["op"] == "construct" and yes["family"] == "option"
                and yes["name"] == "Some" and len(yes["args"]) == 1):
            call, = yes["args"]
            if call["op"] == "call":
                return call
    return None


def with_call(body, call):
    test, yes, no = body["args"]
    return dict(body, args=[test, dict(yes, args=[call]), no])


def handle(file, d):
    """Typecheck against the original interface before erasing a pool slot.

    Retain the identity and location of the handle for the scheduler.
    Never treat its native contents as an algebraic or arithmetic input.
    """
    def fail(node):
        raise Issue(file, node["span"], "V201", "unsupported",
                    "pass a single first pool parameter directly as ~pool to Parallel.init or Scheduler.map, "
                    "or as the first argument of a guarded parallel call")

    body = d.get("body", {})
    pool = body.get("pool")
    call = None
    if d.get("inputs", [])[:1] == [POOL] and optional_array(d["output"]):
        call = accepted_call(body)
        if call and call["args"]:
            pool = call["args"][0]
    if not pool:
        if contains(d):
            fail(d)
        return d
    if (not call and body["op"] != "init" and "ranges" not in body):
        fail(body)
    if (not d.get("params") or d["inputs"][0] != POOL or d["recursive"]
            or d["params"][0]["op"] != "bind"):
        fail(d)
    handle = d["params"][0]
    if (pool["op"] != "var" or pool["slot"] != handle["slot"]
            or pool["type"] != POOL or handle["type"] != POOL):
        fail(pool)
    marker = dict(parameter=0, name=handle["name"], slot=handle["slot"], span=pool["span"])
    if call:
        body = with_call(body, dict(call, args=call["args"][1:], pool=marker))
    else:
        body = dict(body, pool=marker)
    clean = dict(d, inputs=d["inputs"][1:], params=d["params"][1:], body=body)
    if contains(clean):
        fail(body)
    return clean


SCHEDULE = ("jobs", "grain")


def parameters(call):
    """Labels that the caller supplies, in the source function's argument order."""
    return tuple(k for k in SCHEDULE if isinstance(call.get(k), dict))


def configured(call):
    return bool(parameters(call))


def prepare(file, declaration):
    """Erase only settings passed directly to the scheduler. Keep their binding sites."""
    d = handle(file, declaration)
    e = d.get("body", {})
    labels = d.get("scheduleLabels")
    call = accepted_call(e) if optional_array(d.get("output", [])) and e else None
    if call:
        applied = call.get("scheduleLabels", [])
        keys = tuple(k for k in SCHEDULE if k in applied)
    else:
        keys = parameters(e)
    if not labels and not keys:
        return d

    def fail(node):
        raise Issue(file, node["span"], "V201", "unsupported",
                    "pass each labelled ~jobs or ~grain parameter directly to its own setting "
                    "after any pool and before the data, without capturing it")

    start = int("pool" in (call or e))
    count = len(keys)
    expected = [None] * len(declaration["inputs"])
    expected[start:start + count] = keys
    if call:
        if applied != expected or len(call["args"]) != len(d["params"]):
            fail(call)
    elif e.get("op") != "init" and "ranges" not in e:
        fail(e)
    if (d["recursive"] or labels != expected
            or not count or len(d["params"]) <= count or d["inputs"][:count] != [INT] * count):
        fail(d)
    sites, slots = {}, set()
    for i, key in enumerate(keys):
        arg = call["args"][i] if call else e[key]
        param = d["params"][i]
        if (arg.get("op") != "var" or arg["type"] != INT
                or param["op"] != "bind" or param["type"] != INT
                or param["slot"] != arg["slot"] or param["slot"] in slots):
            fail(arg)
        slots.add(param["slot"])
        sites[key] = dict(parameter=start + i, name=param["name"], slot=param["slot"], span=arg["span"])
    if call:
        # The original labels remain available for comparison to the
        # worker signature. Remove only those already accounted for.
        body = with_call(e, dict(call, args=call["args"][count:], **sites))
        remaining = [body]
    else:
        body = dict(e, **sites)
        remaining = [e["length"], e["body"], e.get("initial")]
    for item in terms(remaining):
        if item["op"] == "var" and item["slot"] in slots:
            fail(item)
    return dict(d, params=d["params"][count:], inputs=d["inputs"][count:], body=body)


def example(call):
    """Choose small valid settings for a counterexample. Never override a literal."""
    trials = dict(jobs=2, grain=1)
    return {k: trials[k] for k in parameters(call)}


def public(task):
    """Expose the original argument numbers, including scheduling parameters."""
    offset = int("pool" in task) + len(parameters(task))
    if not offset:
        return task
    captured = [dict(c, parameter=c["parameter"] + offset) for c in task["captures"]]
    return dict(task, lengthParameter=task["lengthParameter"] + offset, captures=captured)
