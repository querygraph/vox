"""Retest noisy pairs or compare two releases of the histogram."""
import argparse
import json
from pathlib import Path

from bench.runtime import PAIR, artifacts, harness
from bench.systems import PROGRAM, digest, machine
from bench.trials import HISTOGRAMS, experiment, validate
from capture import publish


def checked_report(root):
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
    return digest(original), report, binaries, files


def repeat(root, tolerance, rounds, same_binary=False):
    original, report, binaries, files = checked_report(root)
    baseline, candidates, name = original, report, "repeat.json"
    if same_binary:
        # How much variation remains when both commands are identical?
        data = (root / "repeat.json").read_bytes()
        baseline, candidates, name = digest(data), json.loads(data), "noise.json"
        if candidates["original"] != original:
            raise ValueError("repeat used another report")
        binaries["plain"] = binaries["observed"]
    cells = [r for r in candidates["comparisons"] if (r["a"], r["b"]) == PAIR
             and abs(r["results"]["seconds"]["ratio"] - 1) > tolerance]
    repeated = [experiment(report["host"]["system"], binaries, files, PAIR, r["jobs"],
                           r["workload"], report["runs"], rounds, report["expected"]) for r in cells]
    if checked_report(root)[0] != original:
        raise ValueError("report changed during comparison")
    result = dict(original=baseline, tolerance=tolerance, rounds=rounds, comparisons=repeated)
    if same_binary:
        if digest((root / "repeat.json").read_bytes()) != baseline:
            raise ValueError("repeat changed during control")
        result["executables"] = artifacts(binaries)
    publish(root / name, result)


def compare(previous, root, rounds):
    before, old, left, _ = checked_report(previous)
    after, new, right, files = checked_report(root)
    for key in ("host", "workers", "runs", "inputs", "expected", "harness", "annotationFlags"):
        if old[key] != new[key]:
            raise ValueError(f"different {key} in runtime reports")
    # Use the same annotated build on both sides. The native timing
    # protocol calls its first and second command plain and observed.
    binaries = dict(plain=left["observed"], observed=right["observed"])
    checks = validate(binaries, files, new["workers"], new["expected"])
    comparisons = [experiment(new["host"]["system"], binaries, files, PAIR, jobs,
                              case, new["runs"], rounds, new["expected"])
                   for jobs in new["workers"] for case in HISTOGRAMS]
    if (before, after) != (checked_report(previous)[0], checked_report(root)[0]):
        raise ValueError("reports changed during comparison")
    publish(root / "histogram.json", dict(rounds=rounds, checks=checks,
            reports=dict(plain=before, observed=after), executables=artifacts(binaries),
            comparisons=comparisons))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--previous", type=Path, help="pair histogram runs against an older build")
    mode.add_argument("--same-binary", action="store_true",
                      help="measure repeat outliers with the identical command on both sides")
    parser.add_argument("--rounds", type=int, default=12)
    parser.add_argument("--tolerance", type=float, default=0.075)
    args = parser.parse_args()
    if not 0 <= args.tolerance < 1 or args.rounds < 1:
        parser.error("expected positive rounds and tolerance in [0,1)")
    if args.previous:
        compare(args.previous.resolve(), args.directory.resolve(), args.rounds)
    else:
        repeat(args.directory.resolve(), args.tolerance, args.rounds, args.same_binary)
