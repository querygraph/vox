"""Bind named OxCaml predicates to definitions and check their complete types."""
from diagnostics import Issue
from machine_types import BOOL, INT, array, CONTRACT_KEYS as KEYS


def interface(file, d, path, spec):
    # Never narrow a public domain behind the caller's back. Either
    # the signature states it or it applies to every input.
    for key in KEYS:
        request = d.get(key)
        marker = spec.get(key)
        if request and (not marker or marker["name"] != request["name"]):
            raise Issue(file, request["span"], "V301", "contract",
                        f"declare the same [@@vox.{key} {request['name']}] in {path}")
        if marker:
            d = dict(d, **{key: dict(marker, file=path)})
    return d


def bind(file, declarations):
    """Resolve contracts once after signature inclusion for either translation."""
    earlier = {}
    for d in declarations:
        if d["kind"] == "function":
            if any(key in d for key in KEYS):
                d = resolve(file, d, earlier)
            earlier[d["name"]] = d
        yield d


def resolve(file, d, earlier):
    # The compiler preserves the attribute payload but it does not
    # typecheck it as a call. Resolve a single local name here. The
    # reader checks name uniqueness and preserves declaration order.
    resolved = {}
    for key in KEYS:
        if key not in d:
            continue
        marker = d[key]
        name = marker["name"]
        path = marker.get("file", file)

        def fail(why):
            raise Issue(path, marker["span"], "V301", "contract",
                        f"{d['name']} {key} {name}. {why}")

        if key == "ensures_each":
            if not array(d["output"]) or d.get("body", {}).get("op") not in ("init", "tabulate"):
                fail("Use [@@vox.ensures_each] on a Parallel.init worker or an Iarray traversal.")
        elif key == "ensures" and array(d["output"]):
            fail("Use [@@vox.ensures_each p] to check each result of an array traversal.")
        if key != "requires" and d["check"]:
            fail("Use one result predicate or [@@vox.check].")
        if name not in earlier:
            fail("Define the predicate earlier in the implementation.")
        pred = earlier[name]
        if d.get("public", True) and not pred.get("public", True):
            fail("Export the predicate in the signature.")
        if any(k in pred for k in KEYS):
            fail("The predicate needs an unconditional definition.")
        expected = d["inputs"]
        suffix = ""
        if key == "ensures":
            expected = [*expected, d["output"]]
            suffix = " followed by the result"
        elif key == "ensures_each":
            expected = [*expected, INT, d["output"][2]]
            suffix = " followed by the position and one result"
        # pure.ml numbers variables on first sight in the arguments
        # before visiting the result. A precondition never receives
        # variables introduced only by that result.
        if pred["inputs"] != expected or pred["output"] != BOOL:
            fail(f"Expected the same arguments{suffix} and a Boolean answer.")
        resolved[key] = dict(name=name, file=path, span=marker["span"], uid=pred["uid"],
                             arity=pred["arity"])
    return dict(d, **resolved) if resolved else d


def describe(contracts):
    for name, clauses in contracts.items():
        yield " ".join([name, *(f"{k} {clauses[k]['name']}" for k in KEYS if k in clauses)])


def summary(declarations):
    return {d["name"]: {key: d[key] for key in KEYS if key in d}
            for d in declarations if any(key in d for key in KEYS)}
