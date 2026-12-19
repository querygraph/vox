"""A closed vocabulary for the call arguments and cases of Recall.decide.

The compiler supplies field and binder identities. Preserve source order,
including the order inside an or-pattern. Only diagnostics use positions.
No identifier or expression from an editor buffer becomes proof syntax.
"""
from copy import deepcopy

from tables import ACTIONS, BITS, REASONS, term

FACTS = ("inside", "unrestricted", "valid", "expired", "allowed")
LEVEL_ARGS = {"level": "rowLevel", "ceiling": "callerLevel"}
GROUPS = {"gates": (REASONS, ("stopHere", "checkAccess")),
          "replies": (ACTIONS, ("giveId", "omitId"))}
ARGS = {"facts": (5, FACTS), "levels": (2, tuple(LEVEL_ARGS)), "report": (1, BITS)}


def check(data):
    if not isinstance(data, dict) or data.keys() != ARGS.keys() | GROUPS.keys():
        raise ValueError("unexpected decision schema")
    for key, (size, domain) in ARGS.items():
        args = data[key]
        if not isinstance(args, list) or len(args) != size or any(x not in domain for x in args):
            raise ValueError("unexpected decision arguments for " + key)
    for key, (domain, actions) in GROUPS.items():
        arms = data[key]
        if not isinstance(arms, list) or len(arms) != len(actions):
            raise ValueError("wrong number of decision clauses for " + key)
        remaining = list(domain)
        for arm, action in zip(arms, actions, strict=True):
            if (not isinstance(arm, dict) or arm.keys() != {"patterns", "action"} or
                    arm["action"] != action or not isinstance(arm["patterns"], list) or not arm["patterns"]):
                raise ValueError("unexpected decision clause for " + key)
            for x in arm["patterns"]:
                if x not in remaining:
                    raise ValueError("unknown or duplicate pattern in " + key)
                remaining.remove(x)
        if remaining:
            raise ValueError("missing decision patterns in " + key)


def decode(report):
    raw = report["recall"]["operands"]
    def values(items):
        return [item["value"] for item in items]
    data = {key: values(raw[key]) for key in ARGS}
    for key in GROUPS:
        data[key] = [dict(patterns=values(arm["patterns"]), action=arm["action"]["value"])
                     for arm in raw[key]]
    check(data)
    return data


def equations(data):
    check(data)
    def clauses(arms):
        def clause(arm):
            xs = " ∷ ".join(map(term, arm["patterns"]))
            return f"({xs} ∷ [], {arm['action']})"
        return " ∷ ".join([*map(clause, arms), "[]"])
    facts = " ".join(x + "Field" for x in data["facts"])
    left, right = (LEVEL_ARGS[x] for x in data["levels"])
    yield "@GATE_INPUTS@", f"fiveFacts {facts}"
    yield "@ACCESS_INPUTS@", f"compareLevels {left} {right} {data['report'][0]}"
    yield "@VERDICT_CASES@", clauses(data["gates"])
    yield "@DISCLOSURE_CASES@", clauses(data["replies"])


# Retype each change in the native program. The first four also have
# independent negative proofs with the same changed model as input.
CHANGES = {
    "projected_reason": ("facts", {"inside": "unrestricted", "unrestricted": "inside"}),
    "projected_action": ("report", {"false": "true"}),
    "matched_gate": ("gates", {"Outside": "Visible", "Visible": "Outside"}),
    "matched_reply": ("replies", {"Reveal": "Suppress", "Suppress": "Reveal"}),
    "expiry": ("facts", {"expired": "valid"}),
    "purpose": ("facts", {"allowed": "inside"}),
    "clearance": ("levels", {"level": "ceiling", "ceiling": "level"}),
}


def changed(data, name):
    key, change = CHANGES[name]
    result = deepcopy(data)
    def replace(xs):
        return [change.get(x, x) for x in xs]
    if key in GROUPS:
        for arm in result[key]:
            arm["patterns"] = replace(arm["patterns"])
    else:
        result[key] = replace(result[key])
    check(result)
    return result


CORE_NAMES = {
    "facts": "gateInputs", "report": "accessInputs",
    "gates": "verdictCases", "replies": "disclosureCases",
}
CORE_CHANGES = ("projected_reason", "projected_action", "matched_gate", "matched_reply")


def core_changes():
    """The same typed edits on named constants in the printed core text."""
    def token(key, atom):
        if key == "facts":
            return "vox." + atom + "Field"
        return "std.Bool." + atom if key == "report" else "vox." + term(atom)
    for claim in CORE_CHANGES:
        key, change = CHANGES[claim]
        first = next(iter(change))
        yield " ".join([claim, CORE_NAMES[key], token(key, first), token(key, change[first])])


def negative_edits(data):
    clean = dict(equations(data))
    for claim in CORE_CHANGES:
        difference, = [(clean[k], v) for k, v in equations(changed(data, claim)) if clean[k] != v]
        yield claim, *difference
