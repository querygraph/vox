"""Finite proof search. Enumerate inputs only. AnTT computes the answers."""
from itertools import product

from diagnostics import Issue


def enumerations(declarations):
    result = {"bool": ("false", "true")}
    for d in declarations:
        if d["kind"] == "data" and not d["arity"] and all(not c["fields"] for c in d["constructors"]):
            result[d["name"]] = tuple(c["name"] for c in d["constructors"])
    return result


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


def marked(declarations):
    return [d for d in declarations if d["kind"] == "function" and d["check"] is not None]


def targets(declarations):
    return {"Code.check_" + d["name"]: d["name"] for d in marked(declarations)}


class Budget:
    def __init__(self, limit):
        self.remaining = limit


def proofs(file, declarations, budget):
    """Build cases for every marked predicate, or fail the entire check."""
    if isinstance(budget, int):
        budget = Budget(budget)
    domains = enumerations(declarations)
    for d in marked(declarations):
        location = d.get("check_file", file)

        def fail(reason):
            raise Issue(location, d["check"], "V201", "unsupported", reason)

        if d["output"] != ["data", "bool"]:
            fail("[@@vox.check] requires a Boolean property")
        rows, count = [], 1
        for ty in d["inputs"]:
            if len(ty) != 2 or ty[0] != "data" or ty[1] not in domains:
                fail("automatic cases need bool or enumerations without fields, use an AnTT law here")
            options = domains[ty[1]]
            count *= len(options)
            rows.append(options)
        if count > budget.remaining:
            raise Issue(location, d["check"], "V402", "resource",
                        f"{d['name']} needs {count} cases with {budget.remaining} remaining, raise --cases or write a proof")
        budget.remaining -= count
        yield d, product(*rows)
