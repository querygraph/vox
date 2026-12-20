"""Validate a native V8 run and summarize every case, with paired controls."""
import argparse
import csv
import gzip
import json
import math
from pathlib import Path
from statistics import median
import sys

import measure
from bench.stats import paired
from workloads import groups


def load(path):
    raw = path.read_bytes()
    report = json.loads(gzip.decompress(raw) if path.suffix == ".gz" else raw)
    measure.verify(report)
    system = report["host"]["system"]
    if system not in ("Linux", "Darwin"):
        raise ValueError("expected a macOS or Linux run")
    for row in report["times"]:
        if (not math.isclose(row["effectiveCpus"], row["cpu"] / row["seconds"])
                or system == "Linux" and row["instructions"] is not None):
            raise ValueError("inconsistent process counters for " + row["key"])
    return report


def tails(ns):
    ordered = sorted(ns)
    return {f"p{p}Us": ordered[math.ceil(len(ordered) * p / 100) - 1] / 1e3
            if ordered else None for p in (50, 95, 99)}


def baseline(group):
    # Reuse is the strongest serial shortcut for shared queries with
    # decreasing limits and no deadlines. Also include direct in the CSV.
    for side in ("reuse", "direct", "plain"):
        for case in group:
            if case.side == side:
                return case
    raise ValueError("need a serial control")


def summarize(report):
    rows = {case.key: [] for group in groups() for case in group}
    for row in report["times"]:
        rows[row["key"]].append(row)
    for group in groups():
        base = baseline(group)
        control = rows[base.key]
        for case in group:
            trials = rows[case.key]

            def compare(field):
                a, b = [[t[field] for t in series] for series in (control, trials)]
                if None in a or None in b:
                    return None
                return paired(a, b)["ratio"]

            wall = [1e3 * t["seconds"] / case.runs for t in trials]
            allocation = report["allocation"].get(case.key)
            timings = tails(ns for t in trials for ns in t["nanos"])
            readers = [ns for t in trials for r in t["readers"] for ns in r]
            reader_rate = median(sum(map(len, t["readers"])) / t["seconds"]
                                 for t in trials) if readers else None
            yield dict(key=case.key, control=base.key, rounds=len(trials), runs=case.runs,
                       minMs=min(wall), medianMs=median(wall),
                       cpuMs=median(t["cpu"] for t in trials) * 1e3 / case.runs,
                       peakMiB=median(t["peakBytes"] for t in trials) / 2**20,
                       allocatedBytes=allocation, **timings, reads=len(readers),
                       readsPerSecond=reader_rate,
                       **{"read" + k[0].upper() + k[1:]: v for k, v in tails(readers).items()},
                       wallRatio=compare("seconds"), cpuRatio=compare("cpu"),
                       peakRatio=compare("peakBytes"), instructionRatio=compare("instructions"))


def write(report, out):
    rows = list(summarize(report))
    writer = csv.DictWriter(out, fieldnames=rows[0].keys(), lineterminator="\n")
    writer.writeheader()
    for row in rows:
        writer.writerow({k: f"{v:.6f}" if isinstance(v, float) else v for k, v in row.items()})


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("run", type=Path)
    args = parser.parse_args()
    write(load(args.run), sys.stdout)
