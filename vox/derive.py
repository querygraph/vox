"""Proof by cases. Split inputs only. AnTT computes the answers."""
from itertools import product

from diagnostics import Issue


def families(declarations):
    element = ["param", 0]
    shapes = {
        "bool": [("false", []), ("true", [])],
        "list": [("[]", []), ("::", [element, ["data", "list", element]])],
        "option": [("None", []), ("Some", [element])],
    }
    for d in declarations:
        if d["kind"] == "data":
            shapes[d["name"]] = [(c["name"], c["fields"]) for c in d["constructors"]]
    return shapes


def enumerations(declarations):
    generic = {d["name"] for d in declarations if d["kind"] == "data" and d["arity"]}
    return {name: tuple(tag for tag, _ in choices)
            for name, choices in families(declarations).items()
            if name not in generic and all(not fields for _, fields in choices)}


def equality(family):
    return "equal₀" + family


def compare(family, tags):
    name = equality(family)
    ty = "Bool" if family == "bool" else family
    yield f"abbrev {name} : {ty} → {ty} → Bool"
    for tag in tags:
        yield f"{name} {tag} {tag} = true"
    if len(tags) > 1:
        yield f"{name} _ _ = false"


def observes(d):
    return d.get("check") is not None or "ensures" in d


def requested(d):
    return observes(d) or "gate" in d


def marked(declarations):
    return [d for d in declarations if d["kind"] == "function" and requested(d)]


def claim(d):
    if not observes(d):
        return "calls_" + d["name"]
    return ("contract_" if "ensures" in d or "requires" in d else "check_") + d["name"]


def targets(declarations):
    return {"Code." + claim(d): d["name"] for d in marked(declarations)}


def marker(file, d):
    if "ensures" in d:
        rule = d["ensures"]
        return rule.get("file", file), rule["span"]
    if d.get("check"):
        return d.get("check_file", file), d["check"]
    return file, d["sites"][0]["span"]


def application(d, args, *, unit="", head=None):
    """The Boolean observation, shared by the theorem and its native replay."""
    def call(target):
        return " ".join([(head(target) if head else unit + target["name"]), *args])
    value = call(d) if observes(d) else None
    if "ensures" in d:
        value = f"{call(d['ensures'])} ({value})"
    if "gate" in d and not unit:
        gate = call(d["gate"])
        value = gate if value is None else f"◌&&◌ ({gate}) ({value})"
    if "requires" in d:
        pre = call(d["requires"])
        if unit:
            # Only probe public observations. Native OCaml || is lazy.
            return f"not ({pre}) || ({value})"
        return f"cond ({pre}) ({value}) true"
    return value


class Budget:
    def __init__(self, limit):
        self.remaining = limit


def proofs(file, declarations, budget, *, split=None, manual=()):
    """Specialize every marked property or request a proof of its whole type."""
    if isinstance(budget, int):
        budget = Budget(budget)
    domains = enumerations(declarations)
    for d in marked(declarations):
        location, span = marker(file, d)

        def fail(reason):
            raise Issue(location, span, "V201", "unsupported", reason)

        if d["check"] is not None and d["output"] != ["data", "bool"]:
            fail("[@@vox.check] requires a Boolean property")
        if d["name"] in manual:
            yield d, None
            continue
        rows, count = [], 1
        for i, ty in enumerate(d["inputs"]):
            options = domains.get(ty[1]) if len(ty) == 2 and ty[0] == "data" else None
            number = len(options) if options else 0
            if not number and split:
                number, options = split(d, i, ty)
            if not number:
                fail("automatic cases need bool or enumerations without fields, use an AnTT law here")
            count *= number
            rows.append(options)
        if count > budget.remaining:
            noun = "case" if count == 1 else "cases"
            raise Issue(location, span, "V402", "resource",
                        f"{d['name']} needs {count} {noun} with {budget.remaining} remaining. "
                        "Raise --cases or write a proof.")
        budget.remaining -= count
        yield d, product(*rows)
