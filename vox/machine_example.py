"""Replay a counterexample against typed expressions before showing it.

Read the compiler's operators directly. In particular, do not rely
on the normalized order of operands or on proof-search branches.
"""
import operator

from diagnostics import Issue
from machine_values import inputs
from machine_fold import TRIAL_LENGTHS
import machine_pool
from machine_search import Search


def quotient(x, y):
    # The replay follows native execution even when an earlier
    # overflow has already made the divisor negative.
    magnitude = abs(x) // abs(y)
    return -magnitude if (x < 0) != (y < 0) else magnitude


ARITHMETIC = {"+": operator.add, "-": operator.sub, "*": operator.mul, "/": quotient}
COMPARISON = {"=": operator.eq, "<>": operator.ne, "<": operator.lt, ">": operator.gt,
              "<=": operator.le, ">=": operator.ge}


class AssertionFailed(Exception):
    pass


class Outside(Exception):
    def __init__(self, message=None):
        self.message = message


def get_cell(array, index):
    return next((c["value"] for c in array["cells"] if c["index"] == index), array["default"])


class Evaluator:
    def __init__(self, module):
        self.module = module
        self.layouts = {k: r for fn, _ in module.functions.values() for k, r in fn.get("layouts", {}).items()}
        self.lo, self.hi = (module.target[key] for key in ("minimum", "maximum"))
        self.errors = []

    def call(self, d, args):
        env = {p["slot"]: x for p, x in zip(d["params"], args, strict=True) if p["op"] == "bind"}
        body = d["body"]
        if body["op"] == "search":
            return self.search(d, args, env)
        if body["op"] == "fold":
            return self.fold(d, args, env)
        if body["op"] in ("init", "tabulate"):
            # Replay the failing call directly. Never materialize a
            # whole array in the editor or enumerate preceding slots.
            n = self.eval(body["length"], env)
            if not 0 <= self.position < n:
                return None
            if body["index"]["op"] == "bind":
                env[body["index"]["slot"]] = self.position
            body = body["body"]
        return self.eval(body, env)

    def search(self, fn, args, env):
        body = fn["body"]
        n = self.eval(body["length"], env)

        op = Search(body["operation"])

        def first(test):
            for i in range(n):
                start = len(self.errors)
                try:
                    if test(i) == op.stop:
                        return dict(tag="Some", value=i)
                finally:
                    for _, fault in self.errors[start:]:
                        fault["searchIndex"] = i
            return dict(tag="None")

        def callback(i):
            env[body["index"]["slot"]] = i
            return self.eval(body["body"], env)

        def result(index):
            if op.decision:
                return op.stop if index["tag"] == "Some" else not op.stop
            if op is Search.INDEX or index["tag"] == "None":
                return index
            source = env[body["length"]["args"][0]["slot"]]
            return dict(tag="Some", value=get_cell(source, index["value"]))

        hit = first(callback)
        answer = result(hit)
        if op.marker in fn and not self.errors:
            expected = first(lambda i: self.condition(fn, op.marker, [*args, i]))
            wanted = result(expected)
            # With equal items a different position may be unobservable.
            if answer != wanted and not self.errors:
                position = min(v["value"] for v in (hit, expected) if v["tag"] == "Some")
                self.errors.append((body, dict(kind=op.marker, criterion=fn[op.marker]["name"],
                                               expected=wanted, searchIndex=position)))
        return answer

    def fold(self, fn, args, env):
        e = fn["body"]
        n = self.eval(e["length"], env)
        value = self.eval(e["seed"], env)
        for i in range(n + 1):
            if "invariant" in fn:
                test = [*args, i, value]
                if not self.condition(fn, "invariant", test):
                    self.errors.append((e, dict(kind="invariant", visited=i, accumulator=value,
                                                predicate=fn["invariant"]["name"], arguments=test)))
            if i == n:
                return value
            env[e["index"]["slot"]] = i
            env[e["accumulator"]["slot"]] = value
            start = len(self.errors)
            try:
                old = value
                value = self.eval(e["body"], env)
                if "step" in fn:
                    inputs = [*args, i, old, value]
                    if not self.condition(fn, "step", inputs):
                        self.errors.append((e, dict(kind="transition", before=old, after=value,
                                                    predicate=fn["step"]["name"], arguments=inputs)))
            finally:
                for _, fault in self.errors[start:]:
                    fault["step"] = i

    def condition(self, fn, key, args):
        test, _ = self.module.functions[fn[key]["name"]]
        return self.call(test, args)

    def eval(self, e, env):
        op = e["op"]
        if op == "empty_option":
            self.errors.append((e, dict(kind="option_get")))
            raise Outside()
        if op in ("assert", "unreachable"):
            if op == "unreachable" or not self.eval(e["args"][0], env):
                self.errors.append((e, dict(kind="assertion")))
                raise AssertionFailed
            return self.eval(e["args"][1], env)
        if op == "invalid_arg":
            if self.check:
                self.errors.append((e, dict(kind="raised", message=e["bytes"])))
            raise Outside(e["bytes"])
        if op == "max_int":
            return self.hi
        if op == "min_int":
            return self.lo
        if op == "integer":
            return e["value"]
        if op == "construct":
            if e["family"] == "option":
                if e["name"] == "None":
                    return dict(tag="None")
                return dict(tag="Some", value=self.eval(e["args"][0], env))
            return e["name"] == "true"
        if op == "match":
            item = self.eval(e["subject"], env)
            for case in e["cases"]:
                pattern = case["pattern"]
                if pattern["op"] == "any":
                    return self.eval(case["body"], env)
                if pattern["name"] != item["tag"]:
                    continue
                inner = env.copy()
                for field in pattern["args"]:
                    if field["op"] == "bind":
                        inner[field["slot"]] = item["value"]
                if "guard" not in case or self.eval(case["guard"], inner):
                    return self.eval(case["body"], inner)
            raise ValueError("missing option branch")
        if op == "record":
            base = self.eval(e["base"], env)["fields"] if e["base"] is not None else {}
            record = self.layouts[e["family"]]
            fields = {}
            for label, item in zip(record["labels"], e["args"], strict=True):
                name = label["name"]
                fields[name] = self.eval(item, env) if item is not None else base[name]
            return dict(record=e["family"], fields=fields)
        if op == "field":
            return self.eval(e["base"], env)["fields"][e["label"]]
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
        if op in ("call", "import"):
            args = [self.eval(a, env) for a in e["args"]]
            owner = self
            if op == "import":
                owner = Evaluator(self.module.libraries.get(e["unit"]) or self.module.provider)
                owner.check, owner.errors = self.check, self.errors
            fn, _ = owner.module.functions[name]
            if "requires" in fn and not owner.condition(fn, "requires", args):
                fault = dict(kind="precondition", function=name,
                             predicate=fn["requires"]["name"], arguments=args)
                if op == "import":
                    fault["unit"] = e["unit"]
                self.errors.append((e, fault))
            return owner.call(fn, args)
        x = read(0)
        if name == "not":
            return not x
        if name == "&&":
            return x and read(1)
        if name == "||":
            return x or read(1)
        if name == "Iarray.length":
            return x["length"]
        y = None if name == "~-" else read(1)
        if name == "/" and y == 0:
            self.errors.append((e, dict(kind="division_by_zero", left=x)))
            raise ZeroDivisionError
        if name == "Iarray.get":
            if not 0 <= y < x["length"]:
                self.errors.append((e, dict(kind="bounds", index=y, length=x["length"])))
                raise Outside
            return get_cell(x, y)
        if name == "~-" or name in ARITHMETIC:
            exact = -x if name == "~-" else ARITHMETIC[name](x, y)
            native = self.lo + (exact - self.lo) % (self.hi - self.lo + 1)
            if native != exact and "wrap" not in e:
                operands = dict(operand=x) if name == "~-" else dict(left=x, right=y)
                self.errors.append((e, dict(kind="overflow", operator=name, **operands,
                                            mathematical=exact, wrapped=native)))
            return native
        return COMPARISON[name](x, y)

    def replay(self, fn, values, position=None):
        self.position = position
        self.check = fn["check"] or "ensures_each" in fn or "same_as" in fn
        try:
            if "requires" in fn and not self.condition(fn, "requires", values):
                return dict(outside=True)
            result = self.call(fn, values)
            key = "ensures_each" if "task" in fn else "ensures"
            if "same_as" in fn:
                name = fn["same_as"]["name"]
                expected = self.condition(fn, "same_as", values)
                if expected != result:
                    self.errors.append((fn["body"], dict(kind="difference", reference=name, expected=expected)))
            if key in fn:
                args = [*values, position, result] if key == "ensures_each" else [*values, result]
                if not self.condition(fn, key, args):
                    self.errors.append((fn["body"], dict(kind="postcondition",
                                                         predicate=fn[key]["name"], arguments=args)))
        except AssertionFailed:
            return dict(exception="Assert_failure")
        except ZeroDivisionError:
            return dict(exception="Division_by_zero")
        except Outside as exc:
            if exc.message is not None:
                return dict(exception="Invalid_argument", message=exc.message)
            return dict(exception="Invalid_argument")
        if fn["check"] and result is False:
            self.errors.append((fn["body"], dict(kind="property")))
        return dict(value=result)


def owned_range(position, length, grain):
    k = position // grain
    return dict(index=k, start=k * grain, stop=min(length, (k + 1) * grain))


def publication(module, fn, witness):
    """Compute what the caller sees on an explicit native replay.

    The sparse witness describes one worker. An error in a different
    slot can suppress the entire result, even if the selected worker
    returned a value. Apply the same sequential rule as the theorem.
    """
    difference = None
    if "task" in fn:
        args = witness["inputs"]
        n = args[fn["task"]["lengthParameter"]]["length"]
        for i in range(n):
            run = Evaluator(module)
            result = run.replay(fn, args, i)
            if "exception" in result:
                return i, result, None
            if not difference and witness["fault"]["kind"] == "difference":
                for _, fault in run.errors:
                    if fault["kind"] == "difference":
                        difference = dict(position=i, reference=fault["expected"], worker=result["value"])
                        break
    return None, witness["observed"], difference


def show(value, target):
    if isinstance(value, bool):
        return str(value).lower()
    if isinstance(value, dict) and "record" in value:
        text = "; ".join(f"{label} = {show(v, target)}" for label, v in value["fields"].items())
        return "{ " + text + " }"
    if isinstance(value, dict) and "tag" in value:
        if value["tag"] == "None":
            return "None"
        return f"Some ({show(value['value'], target)})"
    if isinstance(value, dict):
        # Keep a short witness pasteable. A large sparse model may
        # describe an array which would never fit in native memory.
        default = show(value["default"], target)
        n = value["length"]
        if n <= 8:
            items = [default] * n
            for cell in value["cells"]:
                items[cell["index"]] = show(cell["value"], target)
            return "[: " + "; ".join(items) + " :]" if items else "[: :]"
        cells = [f"{c['index']} = {show(c['value'], target)}" for c in value["cells"]]
        summary = ", ".join([f"length {n}", f"default {default}", *cells])
        return f"iarray({summary})"
    if value == target["maximum"]:
        return "max_int"
    if value == target["minimum"]:
        return "min_int"
    if value == -target["maximum"]:
        return "(-max_int)"
    return str(value)


def counterexample(module, goal, args, fn, operation, path, missing, reason, *, limit):
    witness = inputs(module.target, goal, args, path, missing)
    if witness is None:
        return None
    run = Evaluator(module)
    values, position = witness
    if goal.search or goal.universal:
        # A validator has to accept the whole input before we may
        # report a bad worker. Limit this complete search as well.
        if values[goal.inputs.index(goal.buffer)]["length"] > limit:
            return None
        if goal.search:
            position = None
    if goal.fold:
        index = goal.inputs.index(goal.buffer)
        if values[index]["length"] not in TRIAL_LENGTHS:
            return None
        position = None
    observed = run.replay(fn, values, position)
    if "outside" in observed:
        return None
    for expr, fault in run.errors:
        if expr is not operation:
            continue
        names = [p.get("name", f"arg{i}") for i, p in enumerate(fn["params"], 1)]
        bindings = ", ".join(f"{n} = {show(v, module.target)}" for n, v in zip(names, values))
        extra = {}
        settings = machine_pool.example(fn.get("task", {}))
        if settings:
            extra["settings"] = settings
            bindings = " ".join(f"~{k}:{v}" for k, v in settings.items()) + ", " + bindings
        if position is not None:
            label = "output slot" if goal.fill else "callback position"
            bindings += f", {label} {position}"
            fault["position"] = position
            if goal.slices:
                task = fn["task"]
                grain = settings.get("grain", task["grain"])
                length = values[task["lengthParameter"]]["length"]
                owner = owned_range(position, length, grain)
                extra["range"] = owner
                bindings += f" in range [{owner['start']}, {owner['stop']})"
        if "searchIndex" in fault:
            bindings += f", search position {fault['searchIndex']}"
        if "step" in fault:
            label = "loop" if goal.counter else "fold"
            bindings += f", {label} index {fault['step']}"
        if "predicate" in fault:
            args = ", ".join(show(x, module.target) for x in fault["arguments"])
            prefix = fault["unit"] + "." if "unit" in fault else ""
            test = f"{prefix}{fault['predicate']}({args})"
            if fault["kind"] == "precondition":
                problem = f"the call to {prefix}{fault['function']} requires {test}"
            elif fault["kind"] == "transition":
                problem = f"the change from {fault['before']} to {fault['after']} violates {test}"
            elif fault["kind"] == "invariant":
                k = fault["visited"]
                stage = "at the initial value" if k == 0 else f"after {k} element{'s' if k != 1 else ''}"
                problem = f"the invariant {test} fails {stage}"
            else:
                problem = f"the result violates {test}"
        elif fault["kind"] in ("first", "test"):
            actual = show(observed["value"], module.target)
            wanted = show(fault["expected"], module.target)
            query = "the first match of" if fault["kind"] == "first" else "a scan using"
            problem = f"it returned {actual} but {query} {fault['criterion']} gives {wanted}"
        elif fault["kind"] == "difference":
            actual = show(observed["value"], module.target)
            expected = show(fault["expected"], module.target)
            problem = f"it returned {actual} where {fault['reference']} returned {expected}"
        elif fault["kind"] == "raised":
            problem = "the checked callback raises Invalid_argument"
        elif fault["kind"] == "option_get":
            problem = "Option.get receives None"
        elif fault["kind"] == "assertion":
            problem = "the assertion is false"
        elif fault["kind"] == "division_by_zero":
            problem = f"dividing {fault['left']} by zero raises Division_by_zero"
        elif fault["kind"] == "overflow":
            op = fault["operator"]
            def number(key):
                return show(fault[key], module.target)
            if op == "~-":
                term = f"-({number('operand')})"
            else:
                right = number("right")
                if right.startswith("-"):
                    right = f"({right})"
                term = f"{number('left')} {op} {right}"
            problem = f"{term} wraps to {number('wrapped')}"
        elif fault["kind"] == "bounds":
            problem = f"index {fault['index']} is outside an array of length {fault['length']}"
        else:
            problem = "the checked property returns false"
        return Issue(module.file, operation.get("check", operation["span"]), "V110", "counterexample",
                     f"{fn['name']} with {bindings} fails because {problem}.",
                     function=fn["name"], inputs=values, goal=reason, fault=fault,
                     observed=observed, target=module.target, **extra)
    return None
