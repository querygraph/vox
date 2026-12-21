"""Audit the checked runtimes and reconstruct paired native measurements."""
import argparse
import json
import math
from pathlib import Path

from bench import trials
import report
import slot_cost
import trees

SIDES = slot_cost.SIDES


def audit(data):
    rounds, runs = data["rounds"], data["runs"]
    if rounds < 2 or rounds % 2 or runs < 1:
        raise ValueError("expected paired rounds and at least one batch")
    slot_cost.check_sources(data["changes"])
    builds = data["builds"]
    slot_cost.compare(*(builds[s] for s in SIDES))
    for side in SIDES:
        first, second = (builds[side]["clients"][k] for k, _ in slot_cost.CLIENTS)
        if first["runtime"] != second["runtime"] or first["driver"] != second["driver"]:
            raise ValueError("different runtimes for the same revision")
    tasks = slot_cost.workloads()
    elements = data["measurements"]
    if any(tasks.keys() != data[k].keys() for k in ("allocation", "measurements", "summary")):
        raise ValueError("missing workload")
    sequence = 0
    for i, j, k in trees.schedule(list(tasks), rounds):
        samples = elements[k][str(j)]
        pair = samples[2 * i - 2:2 * i]
        if len(samples) != 2 * rounds:
            raise ValueError("incomplete observations")
        for row, side in zip(pair, SIDES if i % 2 else reversed(SIDES), strict=True):
            if (row["round"], row["side"], row["sequence"]) != (i, side, sequence):
                raise ValueError("nonadjacent or reordered pair")
            for key in ("seconds", "cpu", "peakBytes", "instructions"):
                metric = row["metrics"][key]
                if metric is None and key == "instructions":
                    continue
                if not math.isfinite(metric) or metric <= 0:
                    raise ValueError("invalid measurement of " + key)
            sequence += 1
    for name, levels in elements.items():
        if set(levels) != set(map(str, trees.JOBS)):
            raise ValueError("unexpected domain count")
        for j, samples in levels.items():
            if any(data["allocation"][name][s][j] <= 0 for s in SIDES):
                raise ValueError("missing allocation profile")
            if trials.summarize(samples, SIDES, rounds) != data["summary"][name][j]:
                raise ValueError("summary does not describe these pairs")


def render(data):
    audit(data)
    rows = []
    label = data["host"]["system"]
    for key in slot_cost.workloads():
        for jobs in trees.JOBS:
            j = str(jobs)
            summary = data["summary"][key][j]
            sample = data["measurements"][key][j]
            a, b = ([r["metrics"]["seconds"] for r in sample if r["side"] == s] for s in SIDES)
            wins = sum(y < x for x, y in zip(a, b, strict=True))
            allocation = " / ".join(f"{data['allocation'][key][s][j] / 2**20:.3f}" for s in SIDES)
            times = []
            for side in ("a", "b"):
                ms = [1000 * summary["seconds"][side][m] / data["runs"] for m in ("min", "median")]
                times.append(" / ".join(f"{v:.3f}" for v in ms))
            rows.append((label, key, jobs or "direct", *times, f"{wins}/{data['rounds']}",
                         f"{1 / summary['seconds']['ratio']:.2f}×",
                         *(report.ratio(summary, k) for k in ("cpu", "peakBytes", "instructions")),
                         allocation))
    headings = ("System", "Workload", "Domains", "Before ms", "After ms", "Wins", "Speed",
                "CPU", "Peak RSS", "Instructions", "MiB allocated")
    return report.table(headings, rows)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("observations", type=Path, nargs="+")
    args = parser.parse_args()
    for path in args.observations:
        print(render(json.loads(path.read_bytes())), end="\n\n")
