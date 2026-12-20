"""Negative controls for the trusted First.select recognizer and lowering."""
from pathlib import Path
import tempfile

import examples
import first
from units import FIRST, replace_once

DENIED = {
    "negative_limit": ("limit < 0", "limit <= 0", "expected resolved Stdlib.<"),
    "initial_budget": ("scan limit [] rows", "scan 0 [] rows", "expected reference to limit"),
    "shadow_rev": ("let rec scan", "let module List = struct let rev xs = xs end in let rec scan",
                   "expected local binding"),
    "loop_back": ("None -> scan left rev tail", "None -> scan left rev pending",
                  "expected reference to tail (onMiss)"),
    "restart": ("(hit :: rev) tail", "(hit :: rev) rows", "expected reference to tail (onHit)"),
    "double_call": ("match decide row with", "let _ = decide row in match decide row with",
                    "expected exhaustive match"),
    "eager_callback": ("if left = 0 then", "if left < 0 then", "expected resolved Stdlib.="),
    "handler": ("match decide row with", "match (try decide row with _ -> None) with",
                "expected direct application (choose)"),
    "change_step": ("(left - 1)", "(left - 2)", "unrecognized operand"),
    "reverse_pending": ("match pending with", "match List.rev pending with", "expected reference to pending"),
}
STALE = "stale or mismatched source for Aurox__First"


def rejections(root, unit):
    text = (root / FIRST.source).read_text()
    results = {}
    for name, (before, after, reason) in DENIED.items():
        results[name] = FIRST.reject(root, "first", unit, [(before, after)], reason)
    with tempfile.TemporaryDirectory() as tmp:
        changed = Path(tmp) / "first.ml"
        changed.write_text(text + "\n")
        results["stale"] = FIRST.inspect(root, "first", source=changed, error=STALE)
    renamed, = FIRST.retype(root, ["first"], unit, text.replace("pending", "remaining"))
    results["renamed"] = first.decode(renamed)
    for role, edit in examples.FIRST_EDITS.items():
        source = replace_once(FIRST.source, text, *edit)
        changed, = FIRST.retype(root, ["first"], unit, source)
        issue = first.counterexample(changed)
        if first.decode(changed) != first.RULE.alternate(role) or not issue:
            raise ValueError("unexpected traversal mutation " + role)
        results[role] = issue.record()
    check_rejections(results)
    return results


def check_rejections(results):
    if results.keys() != DENIED.keys() | first.TERMS.keys() | {"renamed", "stale"}:
        raise ValueError("wrong First.select controls")
    if results["stale"] != STALE or results["renamed"] != first.EXPECTED:
        raise ValueError("missing First.select binding checks")
    for name, (_, _, reason) in DENIED.items():
        if not isinstance(results[name], str) or reason not in results[name]:
            raise ValueError("missing First.select denial " + name)
    for role in first.TERMS:
        item = results[role]
        inputs = item["inputs"]
        rows, limit = inputs["decisions"], inputs["limit"]
        expected = [x for x in rows if x is not None][:limit]
        actual = first.evaluate(first.RULE.alternate(role), limit, rows)
        if (item["code"] != "V105" or item["role"] != role or item["path"] != str(FIRST.source)
                or not item["span"] or expected == actual or expected != item["expected"]
                or actual != item["actual"]):
            raise ValueError("missing First.select counterexample " + role)


def check_evidence(capture):
    if first.decode(capture["aurox"]["first"]) != first.EXPECTED:
        raise ValueError("unexpected First.select program")
    if capture["firstProbe"] != "9288 prefix and visit counts matched, including repeated results.":
        raise ValueError("incomplete First.select probe")
    check_rejections(capture["tests"]["first"])
