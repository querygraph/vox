"""Compare a team's named expectations with already audited file reports."""
import re

from diagnostics import Issue, START


# Internal loop invariants and helper relations are not public result rules.
RESULTS = ("ensures", "ensures_each", "same_as", "first", "test")
IDENTIFIER = r"[a-zA-Z][a-zA-Z0-9_]*"
PUBLIC = re.compile(r"[A-Z][a-zA-Z0-9_]*\." + IDENTIFIER)
CLAIMS = {"contract", "check", "proof", "lifted"}


def promise(definition):
    """Name the input domain and the observation, independently of proof authorship."""
    clauses = []
    if pre := definition.get("requires"):
        clauses.extend(("requires", pre["name"]))
    if definition.get("check"):
        clauses.append("check")
    elif rule := next((key for key in RESULTS if key in definition), None):
        clauses.extend((rule, definition[rule]["name"]))
    else:
        return None
    return " ".join(clauses)


def parse(requests):
    expected = {}
    for request in requests:
        parts = request.split()
        if not parts or not PUBLIC.fullmatch(parts[0]):
            raise ValueError("start --expect with a public function name such as Timeline.advance")
        name, *clauses = parts
        if name in expected:
            raise ValueError("duplicate expectation for " + name)
        rule = clauses
        if len(clauses) >= 2 and clauses[0] == "requires" and re.fullmatch(IDENTIFIER, clauses[1]):
            rule = clauses[2:]
        if rule != ["check"] and not (len(rule) == 2 and rule[0] in RESULTS
                                      and re.fullmatch(IDENTIFIER, rule[1])):
            raise ValueError(f"expected a result rule for {name}, for example "
                             f"--expect '{name} requires valid ensures follows'")
        expected[name] = " ".join(clauses)
    return expected


def observed(fn):
    if fn is None:
        return "no such function"
    if not fn["public"]:
        return "private function"
    if fn.get("outside"):
        return "outside the proof"
    if not any(item["kind"] in CLAIMS for item in fn["claims"]):
        return "no direct result proof"
    return fn.get("promise") or "no public result rule"


def contexts(reports):
    """Index every occurrence, including repeated uses of a provider in a project."""
    units = {}
    for report in reports:
        for unit in report["files"]:
            entries = {fn["name"]: fn for fn in unit["functions"]}
            units.setdefault(unit["unit"], []).append((unit, entries, report))
    return units


def callers(target, reports):
    """Follow a rule to every function whose proof assumes it.

    The first list assumes this rule itself. The second assumes a rule
    that was proved from it, in any number of steps.
    """
    assumes = {}
    for report in reports:
        client = report["files"][-1]
        for name, rules in report["evidence"].get("assumes", {}).items():
            assumes[client["unit"] + "." + name] = rules
    direct = sorted(fn for fn, rules in assumes.items() if target in rules)
    seen, pending = {target, *direct}, list(direct)
    while pending:
        rule = pending.pop()
        above = [fn for fn, rules in assumes.items() if rule in rules and fn not in seen]
        seen.update(above)
        pending.extend(above)
    return dict(direct=direct, indirect=sorted(seen - {target, *direct}))


def show_callers(found):
    if found["direct"]:
        print("  Callers that rely on it", ", ".join(found["direct"]))
    if found["indirect"]:
        print("  Callers above those", ", ".join(found["indirect"]))


def compare(expected, reports, source):
    units = contexts(reports)
    accepted = []
    for target, promised in expected.items():
        unit, name = target.split(".")
        found = units.get(unit, ())
        if not found:
            raise Issue(source, START, "V305", "contract", f"expected {target} {promised}, unit was not checked",
                        function=target, expected=promised, actual="missing unit")
        for context, entries, _ in found:
            file = context["file"]
            fn = entries.get(name)
            actual = observed(fn)
            if actual != promised:
                span = fn["span"] if fn else START
                raise Issue(file, span, "V305", "contract", f"expected {target} {promised}, found {actual}",
                            function=target, expected=promised, actual=actual)
        accepted.append(dict(function=target, promise=promised, occurrences=len(found),
                             callers=callers(target, reports)))
    return accepted
