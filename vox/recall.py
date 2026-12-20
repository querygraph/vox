"""Bind the tested TypeSec executable to these policy and collection units."""
import json

import decision
import ranked
import queries
import operands
import tables
from capture import digest
from units import QUERIES, RANKED, RECALL, RECALL_TEST, TYPESEC, VERIFIED, check_import, replace_once


def check_imports(app, policy, client, reader, grouped):
    for base, user in ((policy, client), (app["ordered"], client),
                       (client, reader), (app["first"], reader),
                       (policy, grouped), (client, grouped), (app["first"], grouped),
                       (app["snapshot"], grouped), (app["parallel"], grouped)):
        check_import(base, user, "recall")


def capture_recall(root, app):
    policy, a = VERIFIED.capture(root, "decisions")
    client, b = RECALL.capture(root, "recall")
    reader, d = RANKED.capture(root, "ranked")
    grouped, e = QUERIES.capture(root, "queries")
    check_imports(app, policy, client, reader, grouped)
    failure = (tables.counterexample(policy) or decision.counterexample(client)
               or ranked.counterexample(reader) or queries.counterexample(grouped))
    if failure:
        raise failure
    pin = json.loads((root / TYPESEC / "policy.json").read_bytes())
    if digest((root / VERIFIED.source).read_bytes()) != pin["sha256"]:
        raise ValueError("the generated module differs from the reviewed TypeSec revision")
    return dict(policy=policy, client=client, ranked=reader, queries=grouped, origin=pin), [*a, *b, *d, *e, RECALL_TEST]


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


# Each row must be rejected for its own behavioral difference. An error
# about some other input, or even a type error, is not a counterexample.
WITNESSES = {
    "projected_reason": ("verdict", "Outside", "Quarantined"),
    "projected_action": ("disclosure", "Suppress", "Redact"),
    "matched_gate": ("gates", "checkAccess", "stopHere"),
    "matched_reply": ("replies", "omitId", "giveId"),
    "expiry": ("verdict", "Denied", "Expired"),
    "purpose": ("verdict", "Denied", "Visible"),
    "clearance": ("labels", "Reveal", "Suppress"),
}


def changed_arguments(root, client):
    text = (root / RECALL.source).read_bytes()
    lines = text.splitlines(keepends=True)
    def offset(point):
        line, column = point
        return sum(map(len, lines[:line - 1])) + column

    # Use the native spans. The order of alternatives in a branch may
    # change, and an identifier can also occur in a comment.
    for claim, (key, change) in operands.CHANGES.items():
        items = client["recall"]["operands"][key]
        if key in operands.GROUPS:
            items = [p for arm in items for p in arm["patterns"]]
        places = {x["value"]: tuple(map(offset, x["span"])) for x in items}
        replacements = {v: text[a:b] for v, (a, b) in places.items()}
        replacements["true"] = b"true"
        edited = text
        for (start, end), v in sorted(((places[k], v) for k, v in change.items()), reverse=True):
            edited = edited[:start] + replacements[v] + edited[end:]
        actual, = RECALL.retype(root, ["recall"], client, edited.decode())
        if operands.decode(actual) != operands.changed(operands.decode(client), claim):
            raise ValueError("wrong retyped input for " + claim)
        error = decision.counterexample(actual)
        if not error:
            raise ValueError("missed changed input for " + claim)
        yield claim, error.record()


def edits():
    policy = {
        "swapLabels": ("match a, b", "match b, a", "labels"),
        "fallback": ("| true, true -> Reveal", "| _ -> Reveal", "disclosure"),
        "wrongColumn": ("match within, report", "match report, within", "disclosure"),
    }
    client = {
        "mutable": ("allowed : bool", "mutable allowed : bool", "expected immutable row.allowed"),
        "guard": ("| Visible ->", "| Visible when r.allowed ->", "exhaustive match"),
        "wildcard": ("| Visible ->", "| _ ->", "expected a constant"),
        "partial": ("| Visible ->", "| Denied ->", "exhaustive match"),
        "computed": ("disclosure within false", "disclosure within (not true)", "searchOnly"),
        "wrongBinding": ("disclosure within false", "disclosure r.allowed false", "expected reference"),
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
    yield RANKED, "ranked", "ranked", ranked.DENIED
    yield QUERIES, "queries", "queries", queries.DENIED


def rejections(root, data):
    results = dict(changed_answers(root, data["policy"]))
    results.update(changed_arguments(root, data["client"]))
    results.update(ranked.changes(root, data["ranked"]))
    results.update(queries.RULE.changes(root, QUERIES, "queries", data["queries"], queries.EDITS,
                                        queries.decode, queries.counterexample, prefix="queries_"))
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
    queries.RULE.check_changes(QUERIES.source, results, "V109", prefix="queries_")
    expected.update("queries_" + key for key in queries.EXPECTED)
    ranked.check_rejections(results)
    expected.update("ranked_" + key for key in ranked.EXPECTED)
    expected.update(operands.CHANGES)
    for name, (role, want, got) in WITNESSES.items():
        issue = results.get(name)
        fields = dict(code="V104", role=role, expected=want, actual=got, path=str(RECALL.source))
        if (not isinstance(issue, dict) or not issue.get("inputs")
                or any(issue.get(k) != v for k, v in fields.items())):
            raise ValueError("missing decision counterexample " + name)
    for _, _, _, cases in edits():
        expected.update(cases)
        for name, (_, _, reason) in cases.items():
            error = results.get(name)
            if not isinstance(error, str) or reason not in error:
                raise ValueError("missing typed rejection " + name)
    if set(results) != expected:
        raise ValueError("unexpected recall rejection")


def check_probe(summary):
    if summary != ("512 policy cases, 2048 controls, 18432 ordered prefixes, 3092 ranked reads, "
                   "1376 grouped requests. "
                   "Limit one returns B with or without A."):
        raise ValueError("incomplete recall probe")


def check_evidence(capture):
    data = capture["recall"]
    check_imports(capture["aurox"], data["policy"], data["client"], data["ranked"], data["queries"])
    if queries.decode(data["queries"]) != queries.EXPECTED:
        raise ValueError("unexpected grouped program")
    if ranked.decode(data["ranked"]) != ranked.EXPECTED:
        raise ValueError("unexpected ranked program")
    pin = data["origin"]
    if (pin != json.loads((TYPESEC / "policy.json").read_bytes())
            or pin["sha256"] != capture["inputs"][str(VERIFIED.source)]):
        raise ValueError("unreviewed TypeSec source")
    check_probe(capture["recallProbe"])
    check_rejections(capture["tests"]["recall"])
