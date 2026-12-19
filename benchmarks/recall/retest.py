"""Repeat narrow ranges, measure a noise control or lengthen the policy trials."""
import argparse
import json
import os
from pathlib import Path
import tempfile

from bench.systems import machine
from capture import digest, publish
import measure
import ranges

LABELS = ("bounded-a", "bounded-b")
DRIVER = Path("_build/default/benchmarks/recall/driver.exe")


def settings(mode, original):
    if mode == "policy":
        return (measure.SIDES, measure.PREFIXES, [original["executable"]] * 2, 12, 64)
    same = mode == "noise"
    sides = LABELS if same else ranges.SIDES
    # A single row cannot benefit from compaction. Two is the first
    # point where the private buffer can replace more than one slot.
    workloads = {w: xs for w, xs in ranges.answers().items()
                 if int(w.split("-")[1]) <= (1 if same else 2)}
    bins = [original["executables"][s] for s in ranges.SIDES]
    return sides, workloads, ([bins[1]] * 2 if same else bins), 24, 16


def verify(mode, previous, report):
    original = json.loads(previous)
    (measure if mode == "policy" else ranges).verify(original)
    sides, answers, binaries, rounds, runs = settings(mode, original)
    if (report["original"] != digest(previous) or report["mode"] != mode
            or report["driver"] != digest(Path(__file__).read_bytes())
            or report["host"] != original["host"] or report["budget"] != original["budget"]
            or report["programs"] != binaries or report["rounds"] != rounds or report["runs"] != runs):
        raise ValueError("different inputs, configuration or binaries for repeat")
    measure.verify_trials(mode, report, sides, answers)


def rerun(mode, root):
    previous = (root / "report.json").read_bytes()
    original = json.loads(previous)
    (measure if mode == "policy" else ranges).verify(original)
    if original["host"] != machine():
        raise ValueError("host changed")
    sides, answers, binaries, rounds, runs = settings(mode, original)
    if mode == "policy":
        commands = [[root / DRIVER, side] for side in sides]
    else:
        commands = [[root / name / DRIVER, "paired"] for name in ranges.SIDES]
        if mode == "noise":
            commands[0] = commands[1]
    if [digest(exe.read_bytes()) for exe, _ in commands] != binaries:
        raise ValueError("native binary changed")
    budget, jobs, _ = original["budget"]
    os.environ["LEANOX_MAX_DOMAINS"] = str(budget)
    work = Path(tempfile.mkdtemp(prefix=mode + "-", dir=root))
    print("Experiment", work, flush=True)
    report, _ = measure.experiment(work, sides, commands, answers, jobs, rounds, runs)
    report.update(mode=mode, programs=binaries, original=digest(previous),
                  driver=digest(Path(__file__).read_bytes()))
    verify(mode, (root / "report.json").read_bytes(), report)
    publish(work / "report.json", report)
    publish(root / f"{mode}.json", report)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=["thin", "noise", "policy"])
    parser.add_argument("directory", type=Path, help="original experiment directory with its binaries")
    args = parser.parse_args()
    rerun(args.mode, args.directory.resolve())
