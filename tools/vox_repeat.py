"""Repeat native comparisons outside a chosen paired wall-time band."""
import argparse
import json
from pathlib import Path

from bench.runtime import PAIR, artifacts, harness
from bench.systems import PROGRAM, digest, machine
from bench.trials import experiment
from capture import publish


def repeat(root, tolerance, rounds):
    original = (root / "report.json").read_bytes()
    report = json.loads(original)
    host = machine()
    if report["host"] != host or report["harness"] != harness():
        raise ValueError("host or measurement code changed")
    binaries = {k: [root / k / "_build/default" / PROGRAM] for k in PAIR}
    if not artifacts(binaries).items() <= report["executables"].items():
        raise ValueError("binary changed")
    files = {k: root / "data" / k for k in report["inputs"]}
    if any(report["inputs"][k]["sha256"] != digest(v.read_bytes()) for k, v in files.items()):
        raise ValueError("input changed")
    runs = report["runs"]
    cells = [r for r in report["comparisons"] if (r["a"], r["b"]) == PAIR
             and abs(r["results"]["seconds"]["ratio"] - 1) > tolerance]
    repeated = [experiment(host["system"], binaries, files, PAIR, r["jobs"],
                           r["workload"], runs, rounds, report["expected"]) for r in cells]
    publish(root / "repeat.json", dict(original=digest(original), tolerance=tolerance,
                                       rounds=rounds, comparisons=repeated))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("--rounds", type=int, default=12)
    parser.add_argument("--tolerance", type=float, default=0.075)
    args = parser.parse_args()
    if not 0 <= args.tolerance < 1 or args.rounds < 1:
        parser.error("expected positive rounds and tolerance in [0,1)")
    repeat(args.directory.resolve(), args.tolerance, args.rounds)
