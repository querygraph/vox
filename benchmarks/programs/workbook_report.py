"""Validate a workbook run and print unpaired or paired project timings."""
import argparse
import json
import math
from pathlib import Path
import re
from statistics import median

from bench.stats import paired
from workbook_cost import MODES

METRICS = (("seconds", 1), ("cpu", 1), ("peakBytes", 2**20), ("instructions", 1e9))


def validate(data, baseline=None, *older):
    """Check identities across runs on the same host. Keep timing pairs intact."""
    count, rows, drivers = data["rounds"], data["measurements"], data["drivers"]
    if type(data["jobs"]) is not int or data["jobs"] < 1:
        raise ValueError("expected positive jobs")
    sides = ["current"] if baseline is None else ["current", "reference"]
    if set(drivers) != set(sides) or len(set(drivers.values())) != len(sides):
        raise ValueError("wrong number of different drivers")
    for digest in (data["sources"], data["evidence"], *drivers.values()):
        if not re.fullmatch("[a-f0-9]{64}", digest):
            raise ValueError("missing input, evidence or driver identity")
    if baseline is not None:
        validate(baseline, *older)
        if (baseline["drivers"]["current"] != drivers["reference"]
                or baseline["host"]["system"] != data["host"]["system"]
                or any(data[k] != baseline[k] for k in ("sources", "evidence", "jobs"))):
            raise ValueError("the reference and the original workbook disagree")
    check_rows(count, rows, sides, MODES)
    return sides


def check_rows(count, rows, sides, modes):
    if type(count) is not int or count < 2 or count % 2:
        raise ValueError("expected an even number of rounds")
    order = [(i, side, mode) for i in range(1, count + 1)
             for side in (sides if i % 2 else sides[::-1]) for mode in modes]
    actual = [(row["round"], row["side"], row["mode"]) for row in rows]
    if actual != order:
        raise ValueError("missing, repeated or out-of-order run")
    for key, _ in METRICS:
        values = [r[key] for r in rows]
        if key == "instructions" and all(x is None for x in values):
            continue
        if not all(type(x) in (int, float) and math.isfinite(x) and x > 0 for x in values):
            raise ValueError("bad measurement for " + key)


def table(data, baseline=None, *older, repeat=None):
    sides = validate(data, baseline, *older)
    records = data["measurements"]
    modes = list(MODES)
    if repeat is not None:
        if (baseline is None or data["host"]["system"] != repeat["host"]["system"]
                or any(data[k] != repeat[k] for k in ("sources", "evidence", "drivers", "jobs"))):
            raise ValueError("different inputs for the fixed stores")
        label = "offline, fixed"
        more = [dict(r, mode=label) for r in repeat["measurements"]]
        check_rows(repeat["rounds"], more, sides, (label,))
        modes.append(label)
        records = records + more
    print("| Operation | Driver | Elapsed s | CPU s | Peak MiB | G instructions |")
    print("|---|---|---:|---:|---:|---:|")
    for mode in modes:
        groups = {s: [r for r in records if r["mode"] == mode and r["side"] == s]
                  for s in sides}
        entries = {side: [] for side in reversed(sides)}
        if baseline is not None:
            entries["ratio"] = []
        for key, scale in METRICS:
            if groups["current"][0][key] is None:
                for fields in entries.values():
                    fields.append("—")
                continue
            series = {s: [r[key] / scale for r in rows] for s, rows in groups.items()}
            for side, values in series.items():
                entries[side].append(f"{min(values):.3f} / {median(values):.3f}")
            if baseline is not None:
                ratio = paired(series["reference"], series["current"])["ratio"]
                entries["ratio"].append(f"{ratio:.3f}")
        for name, fields in entries.items():
            print("| " + " | ".join([mode, name, *fields]) + " |")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("run", type=Path)
    parser.add_argument("--baseline", type=Path, action="append", default=[],
                        help="prior workbook result on this host, repeat from newest to oldest")
    parser.add_argument("--repeat", type=Path, help="repeat offline verification on two fixed stores")
    args = parser.parse_args()
    try:
        table(json.loads(args.run.read_bytes()),
              *(json.loads(path.read_bytes()) for path in args.baseline),
              repeat=json.loads(args.repeat.read_bytes()) if args.repeat else None)
    except (ValueError, TypeError, KeyError, OSError) as error:
        parser.error(str(error))
