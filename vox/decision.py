"""Witnesses for wrong arguments or branch assignments in Recall.decide.

Compare the small calls independently. The reported inputs suffice to
reproduce the mismatch even if another clause would mask it in a search.
AnTT has a separate specification and never reads these answers.
"""
from itertools import product

from diagnostics import Issue
import operands
from tables import BITS, LEVELS, expected
from units import RECALL


def mismatch(at, role, inputs, want, got):
    facts = ", ".join(f"{name}={value}" for name, value in inputs.items())
    return Issue(RECALL.source, at["span"], "V104", "counterexample",
                 f"Recall.decide uses {at['value']} in {role}. With {facts}, "
                 f"expected {want} and observed {got}.",
                 role=role, inputs=inputs, actual=got, expected=want)


def counterexample(client):
    raw = client["recall"]["operands"]
    try:
        data = operands.decode(client)
    except ValueError as error:
        # A redundant or-pattern can be well typed. Its value gives no
        # semantic counterexample. The grammar requires a partition.
        for key in operands.GROUPS:
            seen = set()
            for arm in raw[key]:
                for x in arm["patterns"]:
                    if x["value"] in seen:
                        return Issue(RECALL.source, x["span"], "V201", "unsupported",
                                     "Repeated decision pattern " + x["value"])
                    seen.add(x["value"])
        raise error

    for values in product(BITS, repeat=5):
        row = dict(zip(operands.FACTS, values, strict=True))
        args = [row[name] for name in data["facts"]]
        want, = expected("verdict", values)
        got, = expected("verdict", args)
        if want != got:
            i = next(i for i, (a, b) in enumerate(zip(values, args, strict=True)) if a != b)
            return mismatch(raw["facts"][i], "verdict", row, want, got)

    for level, ceiling in product(LEVELS, repeat=2):
        row = dict(level=level, ceiling=ceiling)
        args = [row[name] for name in data["levels"]]
        actual = expected("labels", args)[0]
        correct = expected("labels", (level, ceiling))[0]
        want, = expected("disclosure", (correct, "false"))
        got, = expected("disclosure", (actual, data["report"][0]))
        if want != got:
            if actual != correct:
                i = 0 if args[0] != level else 1
                return mismatch(raw["levels"][i], "labels", row, want, got)
            return mismatch(raw["report"][0], "disclosure", row, want, got)

    # Test all scrutinees. A search with reporting off never encounters
    # Redact, but the function must implement that constructor too.
    for key, (_, actions) in operands.GROUPS.items():
        for arm in raw[key]:
            for pattern in arm["patterns"]:
                value = pattern["value"]
                first = value != "Visible" if key == "gates" else value == "Reveal"
                want = actions[0 if first else 1]
                got = arm["action"]["value"]
                if want != got:
                    return mismatch(pattern, key, {"constructor": value}, want, got)
    return None
