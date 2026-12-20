"""The request and quota selected by the typed First.batch callback."""
from choices import Choices
from diagnostics import Issue
from units import FIRST

EXPECTED = {"index": "requestIndex", "limit": "requestLimit"}
RULE = Choices("Batch", "First.batch", ("readView", "init", "lookup", "index", "search", "limit"),
               {"index": {"requestIndex": "i", "firstIndex": "zero"},
                "limit": {"requestLimit": "k", "noResults": "zero"}}, EXPECTED)
MESSAGE = {
    "index": "Repeating request 0 loses later answers. For limits [0, 1] on one hit, slot 1 is empty.",
    "limit": "Replacing the requested limit by zero drops a hit even for a one-row search.",
}


def decode(unit):
    return RULE.decode(unit["batch"]["events"])


def counterexample(unit):
    for role, item in RULE.sites(unit["batch"]["events"]).items():
        if item["op"] != EXPECTED[role]:
            return Issue(FIRST.source, item["span"], "V108", "counterexample", MESSAGE[role],
                         role=role, expected=EXPECTED[role], actual=item["op"])
    return None


EDITS = {
    "index": ("Iarray.get requests i", "Iarray.get requests 0"),
    "limit": ("select ~limit decide rows)", "select ~limit:0 decide rows)"),
}

DENIED = {
    "pool": ("Parallel.init ?pool", "Parallel.init", "expected reference to pool"),
    "jobs": ("?pool ~jobs ~grain (Iarray.length", "?pool ~jobs:grain ~grain (Iarray.length",
             "expected reference to jobs"),
    "grain": ("~grain (Iarray.length", "~grain:jobs (Iarray.length", "expected reference to grain"),
    "truncate": ("(Iarray.length requests)", "0", "expected direct application"),
    "reverse": ("let rows = Snapshot.read view", "let rows = List.rev (Snapshot.read view)",
                "Snapshot.read"),
    "otherRows": ("select ~limit decide rows)", "select ~limit decide [])",
                  "expected reference to rows"),
    "shadow": ("let limit, decide =", "let select ~limit:_ _ _ = [] in let limit, decide =",
               "expected tuple pattern"),
    "shift": ("Iarray.get requests i", "Iarray.get requests (i + 1)", "unrecognized operand"),
}


def rejections(root, unit):
    tests = {name: FIRST.reject(root, "first", unit, [(before, after)], reason)
             for name, (before, after, reason) in DENIED.items()}
    tests.update(RULE.changes(root, FIRST, "first", unit, EDITS, decode, counterexample))
    check_rejections(tests)
    return tests


def check_rejections(tests):
    if tests.keys() != EXPECTED.keys() | DENIED.keys():
        raise ValueError("wrong First.batch controls")
    for name, (_, _, reason) in DENIED.items():
        if not isinstance(tests[name], str) or reason not in tests[name]:
            raise ValueError("missing First.batch control " + name)
    RULE.check_changes(FIRST.source, tests, "V108")


def check_evidence(capture):
    caller = capture["aurox"]["first"]
    if decode(caller) != EXPECTED:
        raise ValueError("unexpected First.batch program")
    if capture["batchProbe"] != "100 batches matched whole-list filtering in request order.":
        raise ValueError("incomplete First.batch probe")
    check_rejections(capture["tests"]["batch"])
