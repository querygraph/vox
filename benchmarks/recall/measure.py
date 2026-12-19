"""Compare two callbacks on the same ranking in the same binary."""
import argparse
import json
import math
import os
from pathlib import Path
import re
import tempfile

from bench import systems, trials
from bench.runtime import PAIR, domains
from capture import FLAGS, OUT, build_targets, digest, fingerprint, inputs, publish, write_snapshot
from units import RECALL, TYPESEC, VERIFIED
from verify import cells

HERE = Path("benchmarks/recall")
# The independent driver computes these same IDs before timing.
PREFIXES = {"mixed": [71, 113, 142, 179, 321, 327, 401, 467],
            "clearance": [0, 1, 2, 6, 9, 15, 17, 18]}
CASES = tuple(PREFIXES)
SIDES = ("predicate", "tables")


def sources():
    source = inputs()
    files = {p: data for p, data in source.items() if p.parent == Path("aurox")}
    for p in [VERIFIED.source, RECALL.source, TYPESEC / "policy.json", TYPESEC / "test_recall.ml",
              HERE / "driver.ml", HERE / "measure.py", Path("dune-project"),
              Path("benchmarks/verify.py"), Path("vox/capture.py"),
              *(Path("vox/bench") / name for name in
                ("native.ml", "trials.py", "stats.py", "runtime.py", "systems.py"))]:
        files[p] = p.read_bytes()
    if digest(files[VERIFIED.source]) != json.loads(files[TYPESEC / "policy.json"])["sha256"]:
        raise ValueError("different TypeSec policy")
    return files


def build(work, files):
    # A private executable uses the same source for the policy, caller,
    # predicate, clock and Memprof counters as the tests it compares.
    native = files[Path("vox/bench/native.ml")]
    meter = native[native.index(b"let allocations run ="):native.index(b"let workload ~jobs")]
    test = files[TYPESEC / "test_recall.ml"]
    oracle = test[:test.index(b"let all_levels =")]
    write_snapshot(work, {**files, HERE / "oracle.ml": oracle, HERE / "meter.ml": meter,
                          HERE / "verified.ml": files[VERIFIED.source],
                          HERE / "recall.ml": files[RECALL.source],
                          HERE / "dune": b"""(executable
 (name driver)
 (libraries aurox unix)
 (ocamlopt_flags (:standard -O3)))
"""})
    target = HERE / "driver.exe"
    build_targets(work, [target], quiet=False)
    return work / "_build/default" / target


def verify_trials(name, report, sides, answers):
    if (report["workers"] != domains(*report["budget"]) or report["answers"] != answers
            or report["annotationFlags"] != FLAGS or min(report["rounds"], report["runs"]) < 1):
        raise ValueError("invalid worker budget, annotation flags or answers")
    comparisons = [(sides, j, w) for j in report["workers"] for w in answers]
    cells(name, report, comparisons, report["runs"])
    required = {"seconds", "processSeconds", "allocatedBytes", "peakBytes", "cpu",
                "processCpu", "effectiveCpus"}
    for cell in report["comparisons"]:
        keys = set(cell["results"])
        if keys != required and keys != required | {"instructions"}:
            raise ValueError("missing or unexpected performance counters")
        for sample in cell["samples"]:
            metrics = sample["metrics"]
            if ({k for k, v in metrics.items() if v is not None} != keys
                    or not all(math.isfinite(metrics[k]) and metrics[k] > 0 for k in keys)
                    or metrics["effectiveCpus"] != metrics["cpu"] / metrics["seconds"]):
                raise ValueError("invalid measurements")


def verify(report):
    if (report["sources"] != fingerprint(sources())
            or not re.fullmatch("[0-9a-f]{64}", report["executable"])):
        raise ValueError("changed recall benchmark inputs or invalid executable hash")
    verify_trials("recall", report, SIDES, PREFIXES)


def experiment(work, sides, programs, answers, jobs, rounds, runs):
    host = systems.machine()
    binaries = dict(zip(PAIR, programs, strict=True))
    executables = {prog[0] for prog in programs}
    shas = {exe: digest(exe.read_bytes()) for exe in executables}
    available = min(len(host["cpus"]), *(int(trials.output([exe], "capacity")) for exe in executables))
    budget = [int(os.environ.get("LEANOX_MAX_DOMAINS", available)), jobs, available]
    workers = domains(*budget)
    comparisons = []
    for j in workers:
        for case in answers:
            cell = trials.experiment(host["system"], binaries, {}, PAIR, j, case, runs, rounds, answers)
            for sample in cell["samples"]:
                sample["side"] = sides[PAIR.index(sample["side"])]
            cell.update(a=sides[0], b=sides[1])
            publish(work / f"{case}-{j}.json", cell)
            comparisons.append(cell)
    if any(sha != digest(exe.read_bytes()) for exe, sha in shas.items()):
        raise ValueError("changed recall binary")
    return dict(host=host, workers=workers, budget=budget, runs=runs, rounds=rounds, annotationFlags=FLAGS,
                answers=answers, comparisons=comparisons), shas


def run(work, jobs, rounds, runs):
    files = sources()
    exe = build(work, files)
    answers = {case: trials.integers(trials.output([exe], "validate", case)) for case in CASES}
    if answers != PREFIXES:
        raise ValueError("independent oracle returned a different prefix")
    report, shas = experiment(work, SIDES, [[exe, side] for side in SIDES], answers, jobs, rounds, runs)
    return dict(report, sources=fingerprint(files), executable=shas[exe])


def main(name, runner, verifier, description):
    parser = argparse.ArgumentParser(description=description)
    parser.add_argument("-j", type=int, default=8)
    parser.add_argument("--rounds", type=int, default=12)
    parser.add_argument("--runs", type=int, default=16)
    parser.add_argument("--verify", type=Path)
    options = parser.parse_args()
    if options.verify:
        verifier(json.loads(options.verify.read_bytes()))
        return
    if min(options.j, options.rounds, options.runs) < 1:
        parser.error("positive jobs, rounds and runs required")
    os.environ["VOX_JOBS"] = str(options.j)
    OUT.mkdir(parents=True, exist_ok=True)
    work = Path(tempfile.mkdtemp(prefix=f"{name}-bench-", dir=OUT.resolve()))
    print("Experiment", work, flush=True)
    report = runner(work, options.j, options.rounds, options.runs)
    verifier(report)
    publish(work / "report.json", report)
    publish(OUT / f"{name}-bench.json", report)


if __name__ == "__main__":
    main("recall", run, verify, __doc__)
