"""Bind the tested TypeSec executable to these policy and collection units."""
import json

import tables
from capture import digest
from units import RECALL, RECALL_TEST, TYPESEC, VERIFIED, replace_once


def check_imports(app, policy, client):
    for base in (policy, app["ordered"]):
        name = base["unit"]
        if (not base["imports"].get(name) or base["imports"][name] != client["imports"].get(name)
                or base["interfaces"][name] != client["interfaces"].get(name)):
            raise ValueError(f"inconsistent recall import for {name}")


def capture_recall(root, app):
    policy, a = VERIFIED.capture(root, "decisions")
    client, b = RECALL.capture(root, "recall")
    check_imports(app, policy, client)
    failure = tables.counterexample(policy)
    if failure:
        raise failure
    pin = json.loads((root / TYPESEC / "policy.json").read_bytes())
    if digest((root / VERIFIED.source).read_bytes()) != pin["sha256"]:
        raise ValueError("the generated module differs from the reviewed TypeSec revision")
    return dict(policy=policy, client=client, origin=pin), [*a, *b, RECALL_TEST]


def output(values):
    return values[0] if len(values) == 1 else "(" + ", ".join(values) + ")"


def changed_answers(root, policy):
    # The retyped mutant must differ at precisely the row later sent
    # to the negative kernel check. A syntax failure cannot pass.
    original = (root / VERIFIED.source).read_text()
    for claim, name, args, before, after in tables.CHANGES:
        head = "| " + ", ".join(args) + " -> "
        edited = replace_once(VERIFIED.source, original, head + output(before), head + output(after))
        actual, = VERIFIED.retype(root, ["decisions"], policy, edited)
        error = tables.counterexample(actual)
        if not error:
            raise ValueError("missed typed policy mutation " + name)
        index, = [i for i, row in enumerate(policy["tables"][name]["rows"])
                  if row["inputs"] == list(args)]
        wanted = tables.decode(policy)
        wanted[name][index] = list(after)
        if tables.decode(actual) != wanted:
            raise ValueError("unexpected changed equations for " + name)
        yield claim, error.record()


def edits():
    policy = {
        "swapLabels": ("match a, b", "match b, a", "labels"),
        "fallback": ("| true, true -> Reveal", "| _ -> Reveal", "disclosure"),
        "wrongColumn": ("match within, report", "match report, within", "disclosure"),
    }
    client = {
        "mutable": ("allowed : bool", "mutable allowed : bool", "expected immutable row.allowed"),
        "scope": ("r.inside r.unrestricted", "r.unrestricted r.inside", "policyVerdict"),
        "expiry": ("r.valid r.expired", "r.valid r.valid", "policyVerdict"),
        "purpose": ("r.expired r.allowed", "r.expired r.inside", "policyVerdict"),
        "clearance": ("labels r.level ceiling", "labels ceiling r.level", "policyLabels"),
        "report": ("disclosure within false", "disclosure within true", "searchOnly"),
        "stub": ("Suppress | Redact -> None", 'Suppress | Redact -> Some ""', "hideId"),
        "denied": ("Denied -> None", "Denied -> Some r.id", "rejectRow"),
        "projection": ("Some r.id", 'Some "constant"', "revealId"),
        "pool": ("filter_map ?pool", "filter_map", "rankedSearch"),
        "jobs": ("~jobs ~grain ~limit (decide", "~jobs:grain ~grain ~limit (decide",
                 "rankedSearch"),
        "limit": ("~limit (decide", "~limit:jobs (decide", "rankedSearch"),
        "order": ("(decide ceiling) rows", "(decide ceiling) [::]", "rankedSearch"),
        "callback": ("(decide ceiling) rows", "(fun _ -> None) rows", "rankedSearch"),
    }
    yield VERIFIED, "decisions", "policy", policy
    yield RECALL, "recall", "client", client


def rejections(root, data):
    results = dict(changed_answers(root, data["policy"]))
    for unit, kind, section, cases in edits():
        for name, (before, after, reason) in cases.items():
            results[name] = unit.reject(root, kind, data[section], [(before, after)], reason)
    check_rejections(results)
    return results


def check_rejections(results):
    expected = set()
    for claim, name, args, before, after in tables.CHANGES:
        expected.add(claim)
        issue = results.get(claim, {})
        fields = dict(code="V103", function=name, inputs=list(args), expected=list(before),
                      actual=list(after), path=str(VERIFIED.source))
        if not isinstance(issue, dict) or any(issue.get(k) != v for k, v in fields.items()):
            raise ValueError("missing policy counterexample " + claim)
    for _, _, _, cases in edits():
        expected.update(cases)
        for name, (_, _, reason) in cases.items():
            error = results.get(name)
            if not isinstance(error, str) or reason not in error:
                raise ValueError("missing typed rejection " + name)
    if set(results) != expected:
        raise ValueError("unexpected recall rejection")


def check_evidence(capture):
    data = capture["recall"]
    check_imports(capture["aurox"], data["policy"], data["client"])
    pin = data["origin"]
    if (pin != json.loads((TYPESEC / "policy.json").read_bytes())
            or pin["sha256"] != capture["inputs"][str(VERIFIED.source)]):
        raise ValueError("unreviewed TypeSec source")
    if capture["recallProbe"] != ("512 policy cases, 2048 controls, 18432 ordered prefixes. "
                                  "Limit one returns B with or without A."):
        raise ValueError("incomplete recall probe")
    check_rejections(capture["tests"]["recall"])
