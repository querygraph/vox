"""Track the exact payload action of each query and policy branch."""
from choices import Choices
from diagnostics import Issue
from units import RANKED, replace_once

EXPECTED = {"miss": "skipPayload", "denied": "skipPayload", "granted": "readPayload"}
ACTIONS = {name: name for name in set(EXPECTED.values())}
RULE = Choices("Ranked", "Ranked.choose",
               ("matchRow", "miss", "checkPolicy", "denied", "granted"),
               {key: ACTIONS for key in EXPECTED}, EXPECTED)
REASONS = {"miss": "the query did not match", "denied": "Recall.decide refused this row",
           "granted": "Recall.decide permitted this row"}


def events(unit):
    data = unit["ranked"]
    if [e["op"] for e in data["search"]["events"]] != ["selectRanked"]:
        raise ValueError("expected Ranked.search to call First.select")
    return data["choose"]["events"]


def decode(unit):
    return RULE.decode(events(unit))


def counterexample(unit):
    for role, event in RULE.sites(events(unit)).items():
        op = event["op"]
        if op != EXPECTED[role]:
            detail = "reads a payload" if op == "readPayload" else "drops the payload"
            return Issue(RANKED.source, event["span"], "V106", "counterexample",
                         f"Ranked.choose {detail} when {REASONS[role]}.",
                         role=role, actual=op, expected=EXPECTED[role])
    return None


# Three edits affect exactly one branch, even though two branches
# in the original program have the same text.
EDITS = {"miss": ("None -> None\n  | Some facts", "None -> Some (reveal row)\n  | Some facts"),
         "denied": ("None -> None\n      | Some _", "None -> Some (reveal row)\n      | Some _"),
         "granted": ("Some _ -> Some (reveal row)", "Some _ -> None")}
DENIED = {
    "eagerPayload": ("match project row with", "let _ = reveal row in match project row with",
                     "expected exhaustive match"),
    "fakeQuery": ("match project row", "match None", "matchRow"),
    "skipPolicy": ("match Recall.decide ceiling facts", "match Some facts", "checkPolicy"),
    "changeLimit": ("First.select ~limit", "First.select ~limit:1", "selectRanked"),
    "changeOrder": ("~reveal) rows", "~reveal) (List.rev rows)", "selectRanked"),
    "fakeCallback": ("(choose ~ceiling ~project ~reveal)", "(fun _ -> None)", "selectRanked"),
}


def changes(root, unit):
    source = (root / RANKED.source).read_text()
    for role, edit in EDITS.items():
        text = replace_once(RANKED.source, source, *edit)
        changed, = RANKED.retype(root, ["ranked"], unit, text)
        issue = counterexample(changed)
        if not issue or decode(changed) != RULE.alternate(role):
            raise ValueError("wrong retyped action " + role)
        yield "ranked_" + role, issue.record()


def check_rejections(results):
    for role, want in EXPECTED.items():
        item = results.get("ranked_" + role)
        got = RULE.alternate(role)[role]
        if (not isinstance(item, dict) or item.get("role") != role or item.get("code") != "V106"
                or item.get("path") != str(RANKED.source) or not item.get("span")
                or item.get("actual") != got or item.get("expected") != want):
            raise ValueError("missing Ranked.choose control for " + role)
