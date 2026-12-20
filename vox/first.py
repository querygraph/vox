"""Translate the five variable operands of the typed First.select loop.

There is no source-text substitution by the client. Only the choices in
TERMS may appear in the rendered program, one per named position.
"""
from itertools import product
from pathlib import Path

from diagnostics import Issue
from units import FIRST

QUOTA = {"sameQuota": "suc k", "spendOne": "k"}
RETURN = {"restoreOrder": "reverse rev", "reverseOrder": "rev"}
TERMS = {"full": RETURN, "empty": RETURN, "miss": QUOTA, "hit": QUOTA,
         "keep": {"keepHit": "x ∷ rev", "loseHit": "rev"}}
SHAPE = ("nonnegative", "whenFull", "full", "whenEmpty", "empty", "choose",
         "onMiss", "miss", "onHit", "hit", "keep", "beginRows")
EXPECTED = dict(full="restoreOrder", empty="restoreOrder", miss="sameQuota",
                hit="spendOne", keep="keepHit")


def sites(unit):
    fields = {}
    for role, event in zip(SHAPE, unit["first"]["events"], strict=True):
        if role in TERMS:
            if event["op"] not in TERMS[role]:
                raise ValueError("invalid First.select operand " + role)
            fields[role] = event
        elif event["op"] != role:
            raise ValueError("expected First.select operation " + role)
    return fields


def decode(unit):
    return {role: event["op"] for role, event in sites(unit).items()}


def equations(fields):
    if fields.keys() != TERMS.keys():
        raise ValueError("wrong First.select operands")
    for role, options in TERMS.items():
        if fields[role] not in options:
            raise ValueError("unknown First.select operand " + role)
        yield "@FIRST_" + role.upper() + "@", options[fields[role]]


def alternate(role):
    other, = TERMS[role].keys() - {EXPECTED[role]}
    return {**EXPECTED, role: other}


def negative_edits(fields):
    # Generate the very same equations as for each retyped control.
    if fields != EXPECTED:
        raise ValueError("unexpected First.select baseline")
    template = Path("vox/proofs/First.antt").read_text()

    def line(role, values):
        slot = "@FIRST_" + role.upper() + "@"
        row, = (s for s in template.splitlines() if slot in s)
        for key, term in equations(values):
            row = row.replace(key, term)
        return row

    for role in TERMS:
        yield "first_" + role, line(role, fields), line(role, alternate(role))


def evaluate(fields, limit, rows):
    rev = []
    left = limit
    for item in rows:
        if not left:
            break
        if item is not None and fields["keep"] == "keepHit":
            rev.insert(0, item)
        if fields["miss" if item is None else "hit"] == "spendOne":
            left -= 1
    return rev[::-1] if fields["empty" if left else "full"] == "restoreOrder" else rev


def counterexample(unit):
    fields = decode(unit)
    if fields == EXPECTED:
        return None
    # Search two distinct hits and one miss in both orders. With more
    # than one edit the witness refers to the actual combination.
    for limit in (1, 2, 3):
        for rows in product((None, 1, 2), repeat=2):
            expected = [x for x in rows if x is not None][:limit]
            got = evaluate(fields, limit, rows)
            if got != expected:
                role = next(r for r in TERMS if fields[r] != EXPECTED[r])
                span = sites(unit)[role]["span"]
                return Issue(FIRST.source, span, "V105", "counterexample",
                             f"First.select uses {fields[role]} for {role}. "
                             f"With limit {limit} and decisions {list(rows)}, "
                             f"expected {expected} and observed {got}.",
                             role=role, inputs=dict(limit=limit, decisions=list(rows)),
                             actual=got, expected=expected)
    # Some simultaneous edits can make another operand unreachable.
    raise ValueError("missing First.select counterexample")
