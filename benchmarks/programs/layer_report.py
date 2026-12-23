"""Reconstruct the cost of an edit under several layers from both measurements."""
import argparse
import math
from pathlib import Path

from bench import trials
from layer_cost import SIDES
from report import SYSTEMS, read, table

BASE = "four"
LABELS = dict(four="first build -j 4", one="first build -j 1", repeat="repeat",
              private="private edit", rule="changed rule")


def checked(data):
    rounds, rows = data["rounds"], data["measurements"]
    order = [(i + 1, side) for i in range(rounds) for side in (reversed(SIDES) if i % 2 else SIDES)]
    if rounds < 2 or rounds % 2 or [(r["round"], r["side"]) for r in rows] != order:
        raise ValueError("missing or misordered builds")
    for row in rows:
        for key in ("seconds", "cpu", "peakBytes", "instructions"):
            value = row["metrics"][key]
            if value is None and key == "instructions":
                continue
            if not math.isfinite(value) or value <= 0:
                raise ValueError(f"invalid {key}")
    summary = {side: trials.summarize(rows, (BASE, side), rounds) for side in SIDES if side != BASE}
    if summary != data["summary"]:
        raise ValueError("summary differs from the measured pairs")
    return summary


def render(root):
    rows, inputs = [], set()
    for host, (_, label) in SYSTEMS.items():
        data = read(root, host, "layers")
        inputs.add((data["sources"], data["rounds"]))
        summary = checked(data)
        for side in LABELS:
            stats = summary["one" if side == BASE else side]
            seconds = stats["seconds"]["a" if side == BASE else "b"]
            ratios = ("1.00" if side == BASE else f"{stats[key]['ratio']:.2f}" if key in stats else "—"
                      for key in ("seconds", "cpu", "instructions"))
            rows.append((label, LABELS[side], f"{seconds['min']:.2f} / {seconds['median']:.2f}", *ratios))
    if len(inputs) != 1:
        raise ValueError("different driver or number of rounds")
    return table(("System", "Build", "s min / median", "Wall", "CPU", "Instructions"), rows)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--data", type=Path, default=Path(__file__).with_name("data"))
    print(render(parser.parse_args().data))
