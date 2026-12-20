"""Record clock, CPU, allocation and resident memory in separate native processes."""
import argparse
import json
import math
import os
from pathlib import Path
import re
import subprocess
import tempfile

import compile_trial
from bench import systems, trials
from workloads import profiles, schedule


def run(command):
    p = subprocess.run(command, stdin=subprocess.DEVNULL, capture_output=True, text=True,
                       timeout=180, env={**os.environ, "LC_ALL": "C"})
    if p.returncode or p.stdout != "ok\n":
        raise ValueError(f"wrong answer from {command} ({p.returncode}): {p.stderr[:500]}")
    return p.stderr


def allocation(binaries, case):
    log = run(case.command(binaries, "profile"))
    match = re.fullmatch(r"allocated (\d+)\n", log)
    if match is None or int(match[1]) <= 0:
        raise ValueError(f"invalid allocation sample for {case.key}: {log[:200]}")
    return int(match[1])


def timed(system, binaries, case):
    timer = ["/usr/bin/time", *(["-l"] if system == "Darwin" else ["-f", "peak %M"])]
    log = run([*timer, *case.command(binaries, "time")])
    sample = trials.parse_metrics(log, system, False)
    vectors = re.findall(r"^(latency|writer|reader) (.*)$", log, re.M)
    label = "writer" if case.phase == "contention" else "latency"
    expected = [label] + (["reader"] * (case.jobs - 1) if label == "writer" else [])
    if [name for name, _ in vectors] != expected:
        raise ValueError("missing latency observations for " + case.key)
    first, *readers = [list(map(int, v.split())) for _, v in vectors]
    return dict(**sample, nanos=first, readers=readers)


def verify_sample(case, sample):
    readers = case.jobs - 1 if case.phase == "contention" else 0
    if len(sample["nanos"]) != case.runs or len(sample["readers"]) != readers:
        raise ValueError("different operation count for " + case.key)
    for field in ("seconds", "cpu", "peakBytes"):
        if not 0 < sample[field] < math.inf:
            raise ValueError(f"invalid {field} for {case.key}")
    if sample["instructions"] is not None and sample["instructions"] <= 0:
        raise ValueError("invalid instruction count")
    for times in [sample["nanos"], *sample["readers"]]:
        if (not times or not all(type(x) is int and x > 0 for x in times)
                or sum(times) > round(1e9 * sample["seconds"])):
            raise ValueError("inconsistent samples for " + case.key)


def verify(report):
    if report["schema"] != 1 or report["build"]["sources"] != compile_trial.inputs():
        raise ValueError("source fingerprint changed")
    packages = report["build"]["packages"]
    if {k: v["version"] for k, v in packages.items()} != compile_trial.VERSIONS:
        raise ValueError("different baseline packages")
    if not re.fullmatch("[0-9a-f]{64}", report["build"]["evidence"]):
        raise ValueError("missing native evidence identity")
    if set(report["allocation"]) != {c.key for c in profiles()}:
        raise ValueError("incomplete allocation matrix")
    if any(type(x) is not int or x <= 0 for x in report["allocation"].values()):
        raise ValueError("invalid allocation counts")
    for (index, case), row in zip(schedule(report["rounds"]), report["times"], strict=True):
        if index != row["round"] or case.key != row["key"]:
            raise ValueError("unexpected trial sequence")
        verify_sample(case, row)


def collect(work, rounds, evidence, output):
    machine = systems.machine()
    binaries, build = compile_trial.build(work, evidence)
    report = dict(schema=1, rounds=rounds, host=machine, build=build, times=[], allocation={})
    total = len(list(schedule(rounds)))
    for case in profiles():
        count = allocation(binaries, case)
        print("allocated", case.key, count, flush=True)
        report["allocation"][case.key] = count
    for index, case in schedule(rounds):
        sample = timed(machine["system"], binaries, case)
        verify_sample(case, sample)
        report["times"].append(dict(round=index, key=case.key, **sample))
        print(f'{len(report["times"])}/{total}', case.key,
              f'{sample["seconds"] * 1000 / case.runs:.6f} ms', flush=True)
        if len(report["times"]) % 25 == 0:
            output.write_text(json.dumps(report))
    if compile_trial.installed() != build["packages"]:
        raise ValueError("baseline changed during measurement")
    compile_trial.vault.checked_bundle(build["evidence"])
    verify(report)
    output.write_text(json.dumps(report, separators=(",", ":")) + "\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--rounds", type=int, default=12)
    parser.add_argument("--evidence", help="verified local checkout evidence, latest by default")
    args = parser.parse_args()
    if args.rounds < 2 or args.rounds % 2:
        parser.error("choose at least two paired rounds and an even total")
    partial = args.output.with_suffix(".partial.json")
    if args.output.exists() or partial.exists():
        parser.error("choose a new path for this run")
    args.output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="vox-first-") as tmp:
        collect(Path(tmp).resolve(), args.rounds, args.evidence, partial)
    partial.replace(args.output)
    print("Checked", args.output, flush=True)


if __name__ == "__main__":
    main()
