"""Reconstruct the paired cost of --review from both predicate measurements."""
import argparse
import math
from pathlib import Path
import re

from bench import trials
from predicate_cost import SIDES
from report import SYSTEMS, read, table

PROMISES = {
    "fares": ("Fare.ticket requires valid ensures correct", 2),
    "privacy": ("Privacy.search ensures correct", 1),
}


def checked(data, name, digests):
    rounds = data["rounds"]
    trial = data[name]
    promise, copies = PROMISES[name]
    if (trial["promise"] != promise or trial["occurrences"] != copies
            or len(set(trial["keys"])) != copies
            or not re.fullmatch("[0-9a-f]{64}", trial["digest"])
            or digests.setdefault(name, trial["digest"]) != trial["digest"]):
        raise ValueError(f"different review for {name}")
    rows = trial["measurements"]
    order = [(i, side) for i in range(rounds + 1)
             for side in (SIDES if i % 2 else SIDES[::-1])]
    if (rounds < 2 or rounds % 2 or
            [(r["round"], r["side"]) for r in rows] != order):
        raise ValueError("missing or misordered review trials")
    for row in rows:
        for key in ("seconds", "cpu", "peakBytes", "instructions"):
            value = row["metrics"][key]
            if value is None and key == "instructions":
                continue
            if not math.isfinite(value) or value <= 0:
                raise ValueError(f"invalid {key}")
    summary = trials.summarize(rows, SIDES, rounds)
    if summary != trial["summary"]:
        raise ValueError("review summary differs from measured pairs")
    return summary


def render(root):
    rows, digests, inputs = [], {}, set()
    for host, (_, label) in SYSTEMS.items():
        data = read(root, host, "predicates")
        inputs.add((data["sources"], data["rounds"]))
        for name, (promise, copies) in PROMISES.items():
            stats = checked(data, name, digests)
            times = [stats["seconds"][key] for key in ("a", "b")]
            rows.append((label, promise.split()[0], copies,
                         *(f"{x['min']:.3f} / {x['median']:.3f}" for x in times),
                         *(f"{stats[k]['ratio']:.3f}" if k in stats else "—"
                           for k in ("seconds", "cpu", "peakBytes", "instructions"))))
    if len(inputs) != 1:
        raise ValueError("different driver or pair count")
    return table(("System", "Function", "Copies", "Name (s)", "Review (s)",
                  "Wall", "CPU", "Peak RSS", "Instructions"), rows)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--data", type=Path, default=Path(__file__).with_name("data"))
    print(render(parser.parse_args().data))
