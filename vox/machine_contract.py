"""Bind named OxCaml predicates to definitions and check their complete types."""
from diagnostics import Issue
from machine_types import BOOL, array

KEYS = ("requires", "ensures")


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

        if array(d["output"]):
            fail("Put the contract on the function called by the worker.")
        if key == "ensures" and d["check"]:
            fail("Use one result predicate or [@@vox.check].")
        if name not in earlier:
            fail("Define the predicate earlier in the implementation.")
        pred = earlier[name]
        if d.get("public", True) and not pred.get("public", True):
            fail("Export the predicate in the signature.")
        if any(k in pred for k in KEYS):
            fail("The predicate needs an unconditional definition.")
        expected = d["inputs"] + ([d["output"]] if key == "ensures" else [])
        # pure.ml numbers variables on first sight in the arguments
        # before visiting the result. A precondition never receives
        # variables introduced only by that result.
        if pred["inputs"] != expected or pred["output"] != BOOL:
            suffix = " followed by the result" if key == "ensures" else ""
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
