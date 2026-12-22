"""Recognize the checked call at a public boundary by its typed operands.

The true branch must pass precisely the data accepted by the guard.
There are no user expressions or worker applications on rejection.
"""
from dataclasses import dataclass

import lower
import machine_pool
from machine_types import BOOL, CONTRACT_KEYS, HI, LO, claim


@dataclass(frozen=True)
class Entry:
    validator: dict
    worker: dict
    test: dict
    use: dict

    @property
    def parallel(self):
        return self.worker["body"]["op"] == "init"

    @property
    def dynamic(self):
        return machine_pool.configured(self.use)

    @property
    def plan_type(self):
        if self.dynamic:
            return "Parallel.Scheduled"
        return "Parallel.Admission" if self.parallel else "Entry.Plan"

    @property
    def result_type(self):
        if self.dynamic:
            return "Parallel.Configured"
        return "Parallel.Admitted" if self.parallel else "Entry.Verified"

    @property
    def verify(self):
        if self.dynamic:
            return "Parallel.configure"
        return "Parallel.admit" if self.parallel else "Entry.verify"

    def plan(self, params):
        def call(fn):
            return lower.app(fn["name"], [*(p.value for p in fn.get("given", ())), LO, HI, *params])
        return lower.product([call(self.validator), call(self.worker)])

    def describe(self):
        def call(d, expr):
            return dict(name=d["name"], uid=d["uid"], span=expr["span"], claim=claim(d))
        route = dict(validator=call(self.validator, self.test), worker=call(self.worker, self.use),
                     arguments=[p["slot"] for p in self.test["args"]])
        for key in machine_pool.parameters(self.use):
            route[key] = self.use[key]
        if "pool" in self.use:
            route["pool"] = self.use["pool"]
        return route


def read(d, earlier, fail):
    if d["check"] or any(key in d for key in CONTRACT_KEYS):
        fail(d, "the entry already covers both branches and takes no precondition")
    if d["arity"] or any(p["op"] != "bind" for p in d["params"]):
        fail(d, "give the entry concrete types and a name for each parameter")
    body = d["body"]
    if body["op"] != "if" or len(body["args"]) != 3 or body["type"] != d["output"]:
        fail(body, "expected if valid xs then Some (work xs) else None")

    def constructor(e, name, count):
        if (e["op"] != "construct" or e["type"] != d["output"] or e["family"] != "option"
                or e["name"] != name or len(e["args"]) != count):
            fail(e, f"expected {name} on this branch of the validated call")
        return e["args"]

    def call(e, result):
        if e["op"] != "call" or e["name"] not in earlier:
            fail(e, "call a function defined earlier in this module")
        fn = earlier[e["name"]][0]
        if (fn["inputs"] != d["inputs"] or fn["output"] != result
                or e["type"] != result or len(e["args"]) != len(d["params"]) or fn["arity"]):
            fail(e, "use the same data arguments and types at each call")
        for arg, p in zip(e["args"], d["params"], strict=True):
            if arg["op"] != "var" or arg["slot"] != p["slot"] or arg["type"] != p["type"]:
                fail(arg, "pass the same unmodified arguments in order to the validator and worker")
        return fn

    test, yes, no = body["args"]
    constructor(no, "None", 0)
    use, = constructor(yes, "Some", 1)
    validator = call(test, BOOL)
    worker = call(use, d["output"][2])
    guard = worker.get("requires", {})
    if not guard.get("universal") or guard["uid"] != validator["uid"] or guard["name"] != validator["name"]:
        fail(test, "use the worker's declared Iarray.for_all precondition here")
    term = worker["body"]
    if ("pool" in use) != ("pool" in term):
        fail(use, "pass the original pool to the worker on acceptance")
    if machine_pool.parameters(use) != machine_pool.parameters(term):
        fail(use, "forward each scheduling argument to its own parameter")
    if "storage" in term or "same_as" in worker or "mapping" in worker:
        fail(use, "use a guarded traversal with its own result predicate")
    if term["op"] == "init":
        if worker["task"]["failures"] and "ensures_each" not in worker and not worker["check"]:
            fail(use, "the public call needs a worker that returns a value at every index")
    elif term["op"] != "tabulate":
        fail(use, "use a guarded traversal or parallel initializer")
    return Entry(validator, worker, test, use)
