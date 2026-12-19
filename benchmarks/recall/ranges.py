"""Pair the bounded collector with the public, unmodified 0.2.0 library."""
from pathlib import Path
import re
import subprocess

from capture import fingerprint
from measure import CASES, HERE, build, experiment, main, sources, verify_trials

REFERENCE = "3704fef7d892e11decccb1a165d019f9a7040caa"
SIDES = ("v0.2.0", "bounded")
# One slot per row, the first grouped case, several full ranges, a
# nonempty tail with no answers requested and an unrestricted search.
CONFIGS = [(1, 8), (2, 8), (512, 8), (513, 0), (512, "all")]


def answers():
    # Each shuffled group of 128 contains exactly 2 or 64 matches.
    counts = {"mixed": 2048, "clearance": 65536}
    return {f"{case}-{grain}-{limit}": [counts[case] if limit == "all" else min(limit, counts[case])]
            for grain, limit in CONFIGS for case in CASES}


def snapshots():
    current = sources()
    path = HERE / "ranges.py"
    current[path] = path.read_bytes()
    previous = dict(current)
    for path in current:
        if path.parent == Path("aurox"):
            # Git stores this symlink as text. The package materializes it.
            stored = "lib/parallel.ml" if path.name == "parallel.ml" else path.as_posix()
            previous[path] = subprocess.check_output(["git", "show", f"{REFERENCE}:{stored}"])
    return dict(zip(SIDES, (previous, current), strict=True))


def verify(report):
    expected = {k: fingerprint(v) for k, v in snapshots().items()}
    if report["reference"] != REFERENCE or report["sources"] != expected:
        raise ValueError("changed reference library or benchmark inputs")
    bins = report["executables"]
    if (set(bins) != set(SIDES) or len(set(bins.values())) != len(bins)
            or any(not re.fullmatch("[0-9a-f]{64}", sha) for sha in bins.values())):
        raise ValueError("expected distinct native binaries")
    verify_trials("ranges", report, SIDES, answers())


def run(work, jobs, rounds, runs):
    inputs = snapshots()
    executables = {name: build(work / name, files) for name, files in inputs.items()}
    programs = [[executables[side], "paired"] for side in SIDES]
    report, shas = experiment(work, SIDES, programs, answers(), jobs, rounds, runs)
    return dict(report, reference=REFERENCE, sources={k: fingerprint(v) for k, v in inputs.items()},
                executables={k: shas[exe] for k, exe in executables.items()})


if __name__ == "__main__":
    main("ranges", run, verify, __doc__)
