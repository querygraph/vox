"""Investigate the spread at grain two with each executable as its own control."""
import argparse
import json
import os
from pathlib import Path

from bench import trials
from bench.runtime import PAIR
from bench.systems import machine
from capture import digest, publish
import ranges
from retest import DRIVER
from verify import cells

# Test both inputs with two copies of the old command, then a new
# comparison and finally two copies of the new command. Use the same
# binary files as the initial measurements. Include both controls.
GROUPS = {"old": (0, 0), "pair": (0, 1), "new": (1, 1)}
CASES = ("mixed-2-8", "clearance-2-8")


def verify(previous, report):
    original = json.loads(previous)
    ranges.verify(original)
    jobs = max(original["workers"])
    if (report["original"] != digest(previous) or report["host"] != original["host"]
            or report["driver"] != digest(Path(__file__).read_bytes())
            or report["executables"] != original["executables"]
            or report["groups"] != {k: list(v) for k, v in GROUPS.items()}):
        raise ValueError("changed control, host or executable")
    for name in GROUPS:
        data = report["samples"][name]
        if data["rounds"] != 24:
            raise ValueError("wrong control length")
        cells("two rows " + name, data, [(PAIR, jobs, w) for w in CASES], original["runs"])
        if any("instructions" not in cell["results"] for cell in data["comparisons"]):
            raise ValueError("missing instruction counts")


def run(root):
    previous = (root / "report.json").read_bytes()
    original = json.loads(previous)
    ranges.verify(original)
    if original["host"] != machine() or original["host"]["system"] != "Darwin":
        raise ValueError("repeat on the original Mac")
    jobs = max(original["workers"])
    os.environ["LEANOX_MAX_DOMAINS"] = str(original["budget"][0])
    bins = [root / side / DRIVER for side in ranges.SIDES]

    def check_binaries():
        if {s: digest(p.read_bytes()) for s, p in zip(ranges.SIDES, bins, strict=True)} != original["executables"]:
            raise ValueError("changed driver executable")

    report = dict(original=digest(previous), host=original["host"], driver=digest(Path(__file__).read_bytes()),
                  executables=original["executables"], groups={k: list(v) for k, v in GROUPS.items()}, samples={})
    check_binaries()
    for name, indexes in GROUPS.items():
        programs = {s: [bins[i], "paired"] for s, i in zip(PAIR, indexes, strict=True)}
        print(name, flush=True)
        pairs = [trials.experiment("Darwin", programs, {}, PAIR, jobs, w, original["runs"], 24,
                                   original["answers"]) for w in CASES]
        report["samples"][name] = dict(rounds=24, comparisons=pairs)
    check_binaries()
    verify((root / "report.json").read_bytes(), report)
    publish(root / "two-rows.json", report)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path, help="original range experiment")
    run(parser.parse_args().directory.resolve())
