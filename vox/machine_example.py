"""Replay a counterexample against typed expressions before showing it.

Read the compiler's operators directly. In particular, do not rely
on the normalized order of operands or on proof-search branches.
"""
import operator

from diagnostics import Issue
from machine_values import inputs

COMPARISON = {"=": operator.eq, "<>": operator.ne, "<": operator.lt, ">": operator.gt,
              "<=": operator.le, ">=": operator.ge}


class Outside(Exception):
    pass


class Evaluator:
    def __init__(self, module):
        self.module = module
        self.lo, self.hi = (module.target[key] for key in ("minimum", "maximum"))
        self.errors = []

    def call(self, d, args):
        env = {p["slot"]: x for p, x in zip(d["params"], args, strict=True) if p["op"] == "bind"}
        return self.eval(d["body"], env)

    def eval(self, e, env):
        op = e["op"]
        if op == "max_int":
            return self.hi
        if op == "min_int":
            return self.lo
        if op == "integer":
            return e["value"]
        if op == "construct":
            return e["name"] == "true"
        if op == "var":
            return env[e["slot"]]
        if op == "let":
            x = self.eval(e["value"], env)
            inner = env.copy()
            if e["pattern"]["op"] == "bind":
                inner[e["pattern"]["slot"]] = x
            return self.eval(e["body"], inner)

        def read(i):
            return self.eval(e["args"][i], env)

        if op == "if":
            return read(1) if read(0) else read(2)
        name = e["name"]
        if op == "call":
            fn, _ = self.module.functions[name]
            return self.call(fn, [self.eval(a, env) for a in e["args"]])
        x = read(0)
        if name == "not":
            return not x
        if name == "&&":
            return x and read(1)
        if name == "||":
            return x or read(1)
        if name == "Iarray.length":
            return x["length"]
        y = read(1)
        if name == "Iarray.get":
            if not 0 <= y < x["length"]:
                self.errors.append((e, dict(kind="bounds", index=y, length=x["length"])))
                raise Outside
            return next((c["value"] for c in x["cells"] if c["index"] == y), x["default"])
        if name in ("+", "-"):
            exact = x + y if name == "+" else x - y
            native = self.lo + (exact - self.lo) % (self.hi - self.lo + 1)
            if native != exact and "wrap" not in e:
                self.errors.append((e, dict(kind="overflow", left=x, operator=name, right=y,
                                            mathematical=exact, wrapped=native)))
            return native
        return COMPARISON[name](x, y)

    def replay(self, fn, values):
        try:
            result = self.call(fn, values)
        except Outside:
            return dict(exception="Invalid_argument")
        if fn["check"] and result is False:
            self.errors.append((fn["body"], dict(kind="property")))
        return dict(value=result)


def show(value, target):
    if isinstance(value, bool):
        return str(value).lower()
    if isinstance(value, dict):
        cells = ", ".join(f"{c['index']} = {show(c['value'], target)}" for c in value["cells"])
        suffix = f", {cells}" if cells else ""
        return f"iarray(length {value['length']}{suffix})"
    if value == target["maximum"]:
        return "max_int"
    if value == target["minimum"]:
        return "min_int"
    return str(value)


def counterexample(module, goal, fn, operation, path, missing, reason):
    values = inputs(module.target, goal, path, missing)
    if values is None:
        return None
    run = Evaluator(module)
    observed = run.replay(fn, values)
    for expr, fault in run.errors:
        if expr is not operation:
            continue
        names = [p.get("name", f"arg{i}") for i, p in enumerate(fn["params"], 1)]
        bindings = ", ".join(f"{n} = {show(v, module.target)}" for n, v in zip(names, values))
        if fault["kind"] == "overflow":
            problem = (f"{fault['left']} {fault['operator']} {fault['right']} "
                       f"wraps to {fault['wrapped']}")
        elif fault["kind"] == "bounds":
            problem = f"index {fault['index']} is outside an array of length {fault['length']}"
        else:
            problem = "the checked property returns false"
        return Issue(module.file, operation["span"], "V110", "counterexample",
                     f"{fn['name']} with {bindings} fails because {problem}.",
                     function=fn["name"], inputs=values, goal=reason, fault=fault,
                     observed=observed, target=module.target)
    return None
