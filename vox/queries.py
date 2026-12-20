"""Follow the timed metadata index and the actual clearance in Queries.decide."""
from choices import Choices
from diagnostics import Issue
from units import QUERIES

EXPECTED = {"clock": "ownClock", "ceiling": "ownCeiling"}
RULE = Choices("Queries", "Queries.decide", ("shared", "timed", "clock", "decide", "ceiling"),
               {"clock": {"ownClock": "i", "firstClock": "zero"},
                "ceiling": {"ownCeiling": "c", "forceSecret": "tsSecret"}}, EXPECTED)
MESSAGE = {
    "clock": "A record can expire after request 0. Reusing its facts can give request 1 an expired ID.",
    "ceiling": "A public request can receive a secret ID when its clearance is replaced by Secret.",
}


def events(unit):
    data = unit["queries"]
    if [e["op"] for e in data["search"]["events"]] != ["prepare", "batch"]:
        raise ValueError("expected Queries.search to prepare a batch")
    return data["decide"]["events"]


def decode(unit):
    return RULE.decode(events(unit))


def counterexample(unit):
    for role, item in RULE.sites(events(unit)).items():
        if item["op"] != EXPECTED[role]:
            return Issue(QUERIES.source, item["span"], "V109", "counterexample", MESSAGE[role],
                         role=role, expected=EXPECTED[role], actual=item["op"])
    return None


EDITS = {"clock": ("Iarray.get rows i", "Iarray.get rows 0"),
         "ceiling": ("Recall.decide ceiling row", "Recall.decide Verified.Secret row")}
DENIED = {
    "queryLimit": ("= limit, decide", "= 0, decide", "expected reference to limit"),
    "queryNumber": ("= limit, decide i ceiling", "= limit, decide 0 ceiling", "expected reference to i"),
    "queryPool": ("First.batch ?pool", "First.batch", "expected reference to pool"),
    "queryPolicy": ("Recall.decide ceiling row", "Some row.id", "decide"),
    "queryFacts": ("Shared row -> row", "Shared row -> {row with expired = false}", "shared"),
    "queryOrder": ("Iarray.mapi prepare requests",
                   "Iarray.mapi prepare (Iarray.of_list (List.rev (Iarray.to_list requests)))",
                   "expected reference to requests"),
}
