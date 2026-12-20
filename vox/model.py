"""Independent decoder and checked evaluation of the scheduler fragment."""
import json
import operator
import subprocess

from program import protocols
import first
import batch
import queries
import ranked
import snapshot
import operands
import tables
from diagnostics import Issue

# These are the only primitive instances with semantics below. In particular
# the polymorphic operations are accepted only at the integer instances.
BINARY = {
    "Stdlib.+": ("add", operator.add), "Stdlib.-": ("sub", operator.sub),
    "Stdlib.*": ("mul", operator.mul), "Stdlib./": ("div", operator.floordiv),
    "Stdlib.min": ("minimum", min), "Stdlib.<": ("lt", operator.lt),
    "Stdlib.>": ("gt", operator.gt), "Stdlib.=": ("eq", operator.eq),
}
APPLY = dict(BINARY.values())


class Expression(tuple):
    """The prover gets only the term. The editor also needs its source location."""
    def __new__(cls, term, span):
        value = super().__new__(cls, term)
        value.span = span
        return value


class BoundError(ArithmeticError):
    def __init__(self, tree, operands, message):
        self.tree = tree
        self.operands = operands
        super().__init__(message)


class Unsupported(ValueError):
    def __init__(self, node, expected):
        self.span = node["span"]
        super().__init__(f"unsupported {node['op']} at {expected}")


def decode(node, depth, expected):
    return Expression(decode_term(node, depth, expected), node["span"])


def decode_term(node, depth, expected):
    """Check types and scope even on unexecuted paths. No source text eval."""
    op, args = node["op"], node["args"]

    def arg(i, ty="int"):
        return decode(args[i], depth, ty)

    def bad():
        raise Unsupported(node, expected)

    if node["type"] != expected:
        bad()
    if op in BINARY and len(args) == 2:
        name, _ = BINARY[op]
        if expected != ("bool" if name in ("lt", "gt", "eq") else "int"):
            bad()
        return name, arg(0), arg(1)
    match op, expected, args:
        case "literal", "int", [i] if type(i) is int and i >= 0:
            return "lit", i
        case "var", "int", [i] if type(i) is int and 0 <= i < depth:
            return "var", i
        case "Stdlib.Sys.max_array_length", "int", []:
            return ("limit",)
        case "Stdlib.||", "bool", [_, _]:
            return "either", arg(0, "bool"), arg(1, "bool")
        case "if", "int", [_, _, _]:
            return "branch", arg(0, "bool"), arg(1), arg(2)
        case "seq", "int", [{"op": "if", "type": "unit", "args": [test, failure]}, _]:
            # The only effect in the fragment is a guard raising invalid_arg.
            match failure:
                case {"op": "Stdlib.invalid_arg", "type": "unit",
                      "args": [{"op": "string", "type": "string", "args": [str()]}]}:
                    return "guard", decode(test, depth, "bool"), arg(1)
        case "let", "int#int", [_, body]:
            return "bind", arg(0), decode(body, depth + 1, expected)
        case "pair", "int#int", [_, _]:
            return "pair", arg(0), arg(1)
    bad()


def program(data):
    chunks, interval = data["definitions"]
    if (chunks["name"], interval["name"]) != ("chunks", "range"):
        raise ValueError("unexpected bindings")
    if (len(chunks["params"]), len(interval["params"])) != (2, 3):
        raise ValueError("unexpected arities")
    maximum = (1 << (data["intBits"] - 1)) - 1
    if not 0 < data["arrayLimit"] <= maximum:
        raise ValueError("invalid target")
    client = {}
    if "aurox" in data:
        client["snapshot"] = snapshot.decode(data["aurox"]["snapshot"])
        client["first"] = first.decode(data["aurox"]["first"])
        client["batch"] = batch.decode(data["aurox"]["first"])
    if "recall" in data:
        client["queries"] = queries.decode(data["recall"]["queries"])
        client["ranked"] = ranked.decode(data["recall"]["ranked"])
        client["tables"] = tables.decode(data["recall"]["policy"])
        client["operands"] = operands.decode(data["recall"]["client"])
    return {**client, "maximum": maximum, "limit": data["arrayLimit"], "protocols": protocols(data),
            "chunks": decode(chunks["body"], 2, "int"),
            "range": decode(interval["body"], 3, "int#int")}


def evaluate(p, tree, env):
    def run(child):
        return evaluate(p, child, env)

    op, *args = tree
    operands = []
    if op == "either":
        return run(args[0]) or run(args[1])
    if op == "branch":
        return run(args[1] if run(args[0]) else args[2])
    if op == "guard":
        if run(args[0]):
            raise BoundError(args[0], [], "guard rejected valid inputs")
        return run(args[1])
    if op == "bind":
        return evaluate(p, args[1], [run(args[0]), *env])
    if op == "pair":
        return [run(args[0]), run(args[1])]
    if op == "var":
        value = env[args[0]]
    elif op == "lit":
        value = args[0]
    elif op == "limit":
        value = p["limit"]
    else:
        a, b = map(run, args)
        operands = [a, b]
        if op == "div" and b == 0:
            raise BoundError(tree, operands, "zero divisor")
        value = APPLY[op](a, b)
    if not 0 <= value <= p["maximum"]:
        raise BoundError(tree, operands, f"{op} out of range: {value}")
    return value


def cases(p):
    limit, maximum = p["limit"], p["maximum"]
    for n in [*range(65), 4096, 4097, limit - 1, limit]:
        for g in [*range(1, 33), 255, limit, maximum - 1, maximum]:
            count = (n + g - 1) // g  # mathematical integers
            yield [g, n], count
            indices = range(count) if count <= 64 else (0, count // 2, count - 1)
            for k in indices:
                yield [g, n, k], [k*g, min(n, (k+1)*g)]


def compare(data, probe):
    p = program(data)
    calls, expected = zip(*cases(p))
    compiled = json.loads(subprocess.check_output(
        [probe, "--calls"], input=json.dumps(calls), text=True))
    for args, spec, actual in zip(calls, expected, compiled, strict=True):
        tree = p["chunks" if len(args) == 2 else "range"]
        value = evaluate(p, tree, args)
        if value != spec or actual != spec:
            raise ValueError(f"{args}: model {value}, compiled {actual}, specification {spec}")
    return {"buildId": data["buildId"], "program": p, "calls": len(calls)}


def linked(probe, args):
    p = subprocess.run([probe, "--calls"], input=json.dumps([args]), capture_output=True, text=True)
    if p.returncode:
        if "Invalid_argument" in p.stderr or "Division_by_zero" in p.stderr:
            return {"raised": p.stderr.splitlines()[0]}
        raise RuntimeError("linked probe failed: " + p.stderr)
    return json.loads(p.stdout)[0]


def counterexample(data, probe=None, file="lib/parallel.ml"):
    """Report only failures of an evaluated obligation on valid inputs.

    Small witnesses precede exhaustive cases. Arithmetic bounds are checked
    even when the compiled final value happens to agree with the spec.
    """
    import itertools
    try:
        p = program(data)
    except Unsupported as exc:
        return Issue(file, exc.span, "V201", "unsupported", str(exc))
    maximum = p["maximum"]
    first = [([maximum, 2], 1), ([1, 0], 0), ([4, 9, 2], [8, 9])]
    for args, expected in itertools.chain(first, cases(p)):
        if args[1] > p["limit"]:
            continue
        name = "chunks" if len(args) == 2 else "range"
        tree = p[name]
        witness = dict(zip(("grain", "n", "k"), args))
        detail = dict(binding="Parallel." + name, inputs=witness, expected=expected,
                      intBits=data["intBits"], maximum=maximum, arrayLimit=p["limit"])
        try:
            value = evaluate(p, tree, args)
        except BoundError as e:
            code = "V101"
            span = e.tree.span
            goal = str(e)
            if len(e.operands) == 2 and e.tree[0] in ("add", "sub", "mul"):
                a, b = e.operands
                symbol = {"add": "+", "sub": "-", "mul": "*"}[e.tree[0]]
                goal = f"required 0 <= {a} {symbol} {b} <= {maximum}"
            reason = str(e)
            if e.tree[0] == "sub" and e.operands and e.operands[0] < e.operands[1]:
                goal += " (nonnegative fragment)"
            detail.update(operation=e.tree[0], operands=e.operands, reason=reason, goal=goal)
        else:
            if value == expected:
                continue
            code, span = "V102", tree.span
            if name == "range" and tree[0] == "bind" and tree[2][0] == "pair":
                span = tree[2][1 if value[0] != expected[0] else 2].span
            goal = f"expected {expected}"
            reason = f"obtained {value}"
            detail.update(model=value, reason="endpoint mismatch" if name == "range" else "count mismatch", goal=goal)
        inputs = ", ".join(f"{key}={val}" for key, val in witness.items())
        msg = f"Parallel.{name} with {inputs} on {data['intBits']}-bit int\n  {reason}"
        if goal != reason:
            msg += "\n  " + goal
        if probe:
            detail["compiled"] = linked(probe, args)
            msg += f"\n  compiled {detail['compiled']}, specified {expected}"
        return Issue(file, span, code, "program", msg, **detail)
    return None
