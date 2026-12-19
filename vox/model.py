"""Independent decoder and checked evaluation of the scheduler fragment."""
import json
import operator
import subprocess

from program import protocols

# These are the only primitive instances with semantics below. In particular
# the polymorphic operations are accepted only at the integer instances.
BINARY = {
    "Stdlib.+": ("add", operator.add), "Stdlib.-": ("sub", operator.sub),
    "Stdlib.*": ("mul", operator.mul), "Stdlib./": ("div", operator.floordiv),
    "Stdlib.min": ("minimum", min), "Stdlib.<": ("lt", operator.lt),
    "Stdlib.>": ("gt", operator.gt), "Stdlib.=": ("eq", operator.eq),
}
APPLY = dict(BINARY.values())


def decode(node, depth, expected):
    """Check types and scope even on unexecuted paths. No source text eval."""
    op, args = node["op"], node["args"]

    def arg(i, ty="int"):
        return decode(args[i], depth, ty)

    def bad():
        raise ValueError(f"{node['span']}: unsupported {op} at {expected}")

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
    return {"maximum": maximum, "limit": data["arrayLimit"], "protocols": protocols(data),
            "chunks": decode(chunks["body"], 2, "int"),
            "range": decode(interval["body"], 3, "int#int")}


def evaluate(p, tree, env):
    def run(child):
        return evaluate(p, child, env)

    op, *args = tree
    if op == "either":
        return run(args[0]) or run(args[1])
    if op == "branch":
        return run(args[1] if run(args[0]) else args[2])
    if op == "guard":
        if run(args[0]):
            raise ValueError("invalid argument")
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
        if op == "div" and b == 0:
            raise ArithmeticError("zero divisor")
        value = APPLY[op](a, b)
    if not 0 <= value <= p["maximum"]:
        raise ArithmeticError(f"{op} out of range: {value}")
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
