"""Recognize the typed equation f (Iarray.get xs i) at the worker boundary."""
from diagnostics import Issue
from lower import specialize
from machine_types import INT, BOOL, array, core, native, render
import type_instance


def payload(t):
    if t[0] == "param":
        return True
    return t[0] == "data" and not native(t) and all(map(payload, t[2:]))


def candidate(d, *, operation="call"):
    # An ordinary scalar helper still uses the arithmetic model.
    # This is the only call shape allowed to connect the groups.
    e = d.get("body", {})
    if (e.get("op") != "init" or len(d["params"]) != 1 or d["recursive"]
            or e["body"]["op"] != operation or len(e["body"]["args"]) != 1
            or not all(array(t) and payload(t[2]) for t in [*d["inputs"], d["output"]])):
        return None
    return e["body"]["name"]


def resolve(file, d, fn):
    """Keep every effect, argument, read and dependency accounted for."""
    task = d["body"]
    call = task["body"]
    access, = call["args"]
    size = task["length"]
    buf, = d["params"]
    index = task["index"]
    source, result = d["inputs"][0][2], d["output"][2]

    def fail(e, message):
        raise Issue(file, e["span"], "V201", "unsupported", message)

    def same(arg, param):
        return (param["op"] == "bind" and arg["op"] == "var"
                and arg["slot"] == param["slot"] and arg["type"] == param["type"])

    if (size["op"] != "primitive" or size["name"] != "Iarray.length"
            or len(size["args"]) != 1 or not same(size["args"][0], buf)):
        fail(size, "use the length of the input to the parallel data function")
    if (access["op"] != "primitive" or access["name"] != "Iarray.get"
            or len(access["args"]) != 2 or not same(access["args"][0], buf)
            or not same(access["args"][1], index) or index["type"] != INT):
        fail(access, "apply the data function to the current cell of the input")
    if "requires" in fn:
        fail(call, "apply a total wrapper that proves the data function's precondition")
    if d.get("public", True) and not fn.get("public", True):
        fail(call, "export the operation named in the pointwise guarantee")
    types = type_instance.arguments(fn, [source], result)
    if types is None or access["type"] != source or call["type"] != result:
        fail(call, "the cell operation must have the input and result element types")
    if d.get("check") and (not fn.get("check") or result != BOOL or "gate" in fn):
        fail(call, "mark a total Boolean data property with [@@vox.check] before lifting it")
    info = dict(name=fn["name"], uid=fn["uid"], types=list(types), span=call["span"],
                source=source, result=result, read=access["span"])
    return dict(d, mapping=info)


def term(info, prefix=""):
    if "unit" in info:
        prefix = "Provider.Code." + prefix
    return "(" + specialize(prefix + info["name"], map(render, info["types"])) + ")"


def predicate(info, buffer):
    a, b = core(info["source"]), core(info["result"])
    module = "Provider.Code" if "unit" in info else "Code"
    ref = " ".join([f'"vox.{module}.{info["name"]}"', *map(core, info["types"])])
    if info["types"]:
        ref = "(" + ref + ")"
    return (f"(Parallel.maps {term(info)} {buffer})",
            f'("vox.Code.Parallel.maps" {a} {b} {ref} {buffer})')


def proof(d, buffer):
    info = d["mapping"]
    f = term(info)
    if d["check"]:
        if "unit" in info:
            witness = " ".join(["Provider.witness₀" + info["name"], *map(render, info["types"])])
            return f"(Parallel.every {f} {buffer} ({witness}))"
        return f"(Parallel.every {f} {buffer} {term(info, 'check_')})"
    return f"(Parallel.map_ok {f} {buffer})"


def connected(functions, targets, manual):
    """An authored element theorem lives in Lib, after Code has been checked."""
    result = {}
    for claim, name in targets.items():
        if claim == "Code.check_" + name and name in functions:
            d, _ = functions[name]
            if d.get("mapping", {}).get("name") in manual:
                claim = "lifted_" + name
        result[claim] = name
    return result


def lift(goal, d, leaf):
    """Close the batch from exactly the element obligation, without new axioms.

    Keep all type applications in Code. In Lib the generated claim
    applies this helper to the author's proof. Audit both exact goals.
    """
    info = d["mapping"]
    name, prop = d["name"], info["name"]
    roots = ["ok₀", *map(render, info["types"])]
    proof = f"(Parallel.every {term(info)} {goal.buffer.name} ({' '.join(roots)}))"
    args = " ".join([*goal.parameters, *goal.binders])
    helper = (f"pub lift₀{name} : Goal_{prop} → Goal_{name}\n"
              f"lift₀{name} ok₀ {args} =\n  finish_{name} {args} {leaf(proof)}")
    wrapper = (f"lifted_{name} : Code.Goal_{name}\n"
               f"lifted_{name} = Code.lift₀{name} proof_{prop}")
    return goal.manual()["goal"] + "\n\n" + helper, wrapper
