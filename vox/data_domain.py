"""Generate the conditions on direct calls in total algebraic code.

Build a Boolean expression in the reader's own typed vocabulary.
None here means that evaluating an expression reaches no restricted
call. Keep conditionals, matches and short-circuit operators lazy.
"""
from diagnostics import Issue
from machine_types import BOOL


def node(e, op, **fields):
    return dict(op=op, span=e["span"], type=BOOL, **fields)


def yes(e):
    return node(e, "construct", name="true", family="bool", args=[])


def both(e, left, right):
    if left is None or right is None:
        return left or right
    return node(e, "primitive", name="&&", args=[left, right])


def branch(e, test, left, right):
    if left is None and right is None:
        return None
    return node(e, "if", args=[test, left or yes(e), right or yes(e)])


class Calls:
    def __init__(self, file, restricted):
        self.file = file
        self.restricted = restricted
        self.sites = []

    def fail(self, e, message):
        raise Issue(self.file, e["span"], "V201", "unsupported", message)

    def sequence(self, e, items):
        answer = None
        for item in items:
            if item is not None:
                answer = both(e, answer, self.rule(item))
        return answer

    def rule(self, e):
        op = e["op"]
        if op in ("var", "negation", "integer"):
            return None
        if op == "reference":
            if e["name"] in self.restricted:
                self.fail(e, "wrap this restricted function in a checked, total helper before passing it")
            return None
        if op in ("lambda", "lambda_cases"):
            # A higher-order callee chooses whether and when to invoke a
            # closure. Do not assume that the closure has a safe domain.
            bodies = [c[k] for c in e.get("cases", [e]) for k in ("guard", "body") if k in c]
            if self.sequence(e, bodies) is not None:
                self.fail(e, "put restricted calls in a named helper with a checked domain")
            return None
        if op == "let":
            value = self.rule(e["value"])
            body = self.rule(e["body"])
            if body is not None:
                body = dict(e, type=BOOL, body=body)
            return both(e, value, body)
        if op == "match":
            subject = self.rule(e["subject"])
            cases = self.cases(e["cases"])
            rest = dict(e, type=BOOL, cases=cases) if cases else None
            return both(e, subject, rest)
        if op == "if":
            cond, left, right = e["args"]
            return both(e, self.rule(cond), branch(e, cond, self.rule(left), self.rule(right)))
        if op == "primitive" and e["name"] in ("&&", "||"):
            first, second = e["args"]
            test, other = self.rule(first), self.rule(second)
            rest = (branch(e, first, other, None) if e["name"] == "&&"
                    else branch(e, first, None, other))
            return both(e, test, rest)
        if op in ("record", "field"):
            return self.sequence(e, [e["base"], *e.get("args", [])])
        if op in ("call", "construct", "primitive", "tuple", "apply", "import"):
            inputs = self.sequence(e, e["args"])
            if op == "call" and e["name"] in self.restricted:
                requirement = self.restricted[e["name"]]
                self.sites.append(dict(name=e["name"], span=e["span"], requires=requirement["name"]))
                check = node(e, "call", name=requirement["name"], args=e["args"])
                return both(e, inputs, check)
            return inputs
        self.fail(e, "unknown operation in a preconditioned data module")

    def cases(self, cases):
        arms = []
        needed = False
        for case in cases:
            test = case.get("guard")
            allowed = self.rule(test) if test else None
            body = self.rule(case["body"])
            if allowed is not None:
                # Check a reached guard even when it returns false.
                # Its own condition occurs just once in the model.
                case = dict(case, admitted=allowed)
            needed |= allowed is not None or body is not None
            arms.append(dict(case, body=body or yes(case["body"])))
        return arms if needed else None

    def prepare(self, d):
        if "cases" in d:
            result = self.cases(d["cases"])
            body = dict(cases=result)
        else:
            result = self.rule(d["body"])
            body = dict(body=result)
        if result is None:
            return d
        # A guard may use the value of the original recursive call.
        # The guard itself checks one body and does not call itself.
        gate = dict(d, **body, recursive=False, output=BOOL, name="admit₀" + d["name"])
        return dict(d, gate=gate, sites=self.sites)


def prepare(file, declarations):
    restricted = {d["name"]: d["requires"] for d in declarations if "requires" in d}
    if not restricted:
        return declarations
    return [Calls(file, restricted).prepare(d) if d["kind"] == "function" else d
            for d in declarations]
