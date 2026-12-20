"""The caller's precise view and the replacement identity in Snapshot.publish."""
import json
import subprocess

from choices import Choices
from diagnostics import Issue
from units import SNAPSHOT, VIEW_API, replace_once

EXPECTED = {"expected": "callerView", "fresh": "newView"}
RULE = Choices("Snapshot", "Snapshot.publish", ("compareAndSet", "expected", "fresh"),
               {"expected": {"callerView": "seen", "reloadHead": "issuedView n"},
                "fresh": {"newView": "appendView s x", "reuseView": "s"}}, EXPECTED)
MESSAGE = {
    "expected": "Reloading the head can overwrite a newer revision with a stale writer's result.",
    "fresh": "Publishing the same view loses the new value and keeps stale writers valid.",
}


def events(unit):
    operations = unit["snapshot"]
    if operations.keys() != {"create", "read", "acquire", "publish"}:
        raise ValueError("unexpected Snapshot operations")
    for name, expected in [("create", "newStore"), ("read", "load"), ("acquire", "load")]:
        if [e["op"] for e in operations[name]["events"]] != [expected]:
            raise ValueError("expected Snapshot." + name)
    return operations["publish"]["events"]


def decode(unit):
    return RULE.decode(events(unit))


def counterexample(unit):
    for role, item in RULE.sites(events(unit)).items():
        if item["op"] != EXPECTED[role]:
            return Issue(SNAPSHOT.source, item["span"], "V107", "counterexample", MESSAGE[role],
                         role=role, expected=EXPECTED[role], actual=item["op"])
    return None


EDITS = {
    "expected": ("store seen (Atomic.make value)", "store (Atomic.get store) (Atomic.make value)"),
    "fresh": ("store seen (Atomic.make value)", "store seen seen"),
}
DENIED = {
    "oldData": ("store seen (Atomic.make value)", "store seen (Atomic.make (Atomic.get seen))",
                "unrecognized operand"),
    "writeInner": ("Atomic.compare_and_set", "Atomic.set seen value; Atomic.compare_and_set",
                   "compareAndSet"),
    "copyToken": ("let acquire store = Atomic.get store",
                  "let acquire store = Atomic.make (Atomic.get (Atomic.get store))", "load"),
    "unconditional": ("Atomic.compare_and_set store seen (Atomic.make value)",
                      "Atomic.set store (Atomic.make value); true", "compareAndSet"),
}
INTERFACE = {
    "exposeView": ("type 'a view : sync_data with 'a", "type 'a view = 'a Atomic.t",
                   "expected an abstract view"),
    "exposeStore": ("type 'a t : sync_data with 'a", "type 'a t = 'a view Atomic.t",
                    "expected an abstract t"),
    "writable": ("val acquire", "val mutate : 'a view -> 'a -> unit\nval acquire",
                 "unexpected Snapshot interface"),
    "wrongType": ("seen:'a view", "seen:'b view", "unexpected type or binding for publish"),
}


def rejections(root, data):
    unit = data["snapshot"]
    tests = {}
    for name, (before, after, reason) in DENIED.items():
        tests[name] = SNAPSHOT.reject(root, "snapshot", unit, [(before, after)], reason)
    tree = root / "_build/default"
    argv = json.loads(subprocess.check_output(
        [tree / "vox/inspect.exe", "arguments", tree / VIEW_API.annotation]))
    for name, (before, after, reason) in INTERFACE.items():
        tests[name] = VIEW_API.reject(root, "snapshot-interface", argv, [(before, after)], reason)
    source = (root / SNAPSHOT.source).read_text()
    for role, edit in EDITS.items():
        changed, = SNAPSHOT.retype(root, ["snapshot"], unit, replace_once(SNAPSHOT.source, source, *edit))
        issue = counterexample(changed)
        if not issue or decode(changed) != RULE.alternate(role):
            raise ValueError("wrong Snapshot.publish change " + role)
        tests[role] = issue.record()
    check_rejections(tests)
    return tests


def check_rejections(tests):
    if tests.keys() != EXPECTED.keys() | INTERFACE.keys() | DENIED.keys():
        raise ValueError("wrong Snapshot controls")
    for name, (_, _, reason) in (DENIED | INTERFACE).items():
        if not isinstance(tests[name], str) or reason not in tests[name]:
            raise ValueError("missing Snapshot control " + name)
    for role in EXPECTED:
        item = tests[role]
        if (not isinstance(item, dict) or item.get("role") != role or item.get("code") != "V107"
                or item.get("path") != str(SNAPSHOT.source) or not item.get("span")
                or item.get("actual") != RULE.alternate(role)[role] or item.get("expected") != EXPECTED[role]):
            raise ValueError("missing Snapshot counterexample " + role)


def check_evidence(capture):
    app = capture["aurox"]
    unit = app["snapshot"]
    if (decode(unit) != EXPECTED or app["viewApi"] != unit["imports"][unit["unit"]]):
        raise ValueError("inconsistent Snapshot interface or program")
    n = min(8, capture["slotProbe"][0]["capacity"])
    expected = f"{n} snapshot writers, {1024*n} committed updates. Retained views stayed stable."
    if capture["snapshotProbe"] != expected:
        raise ValueError("incomplete Snapshot probe")
    check_rejections(capture["tests"]["snapshot"])
