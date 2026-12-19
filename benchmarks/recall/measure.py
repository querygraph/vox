"""Compare two callbacks on the same ranking in the same binary."""
import argparse
import json
import os
from pathlib import Path
import tempfile

from bench import systems, trials
from bench.runtime import PAIR, domains
from capture import OUT, build_targets, digest, fingerprint, inputs, publish, write_snapshot
from units import RECALL, TYPESEC, VERIFIED
from verify import cells

HERE = Path("benchmarks/recall")
CASES = ("mixed", "clearance")
SIDES = ("predicate", "tables")


def sources():
    source = inputs()
    files = {p: data for p, data in source.items() if p.parent == Path("aurox")}
    for p in [VERIFIED.source, RECALL.source, TYPESEC / "policy.json", TYPESEC / "test_recall.ml",
              HERE / "driver.ml", HERE / "measure.py", Path("dune-project"),
              *(Path("vox/bench") / name for name in ("native.ml", "trials.py", "stats.py"))]:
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


def verify(report):
    if report["sources"] != fingerprint(sources()):
        raise ValueError("changed recall benchmark inputs")
    if (report["workers"] != domains(*report["budget"])
            or set(report["answers"]) != set(CASES)
            or any(len(xs) != 8 or sorted(set(xs)) != xs for xs in report["answers"].values())):
        raise ValueError("invalid worker budget or oracle answers")
    comparisons = [(SIDES, j, w) for j in report["workers"] for w in CASES]
    cells("recall", report, comparisons, report["runs"])


def run(jobs, rounds, runs):
    if min(jobs, rounds, runs) < 1:
        raise ValueError("positive jobs, rounds and runs required")
    os.environ["VOX_JOBS"] = str(jobs)
    OUT.mkdir(parents=True, exist_ok=True)
    work = Path(tempfile.mkdtemp(prefix="recall-bench-", dir=OUT.resolve()))
    print("Recall experiment", work, flush=True)
    host, files = systems.machine(), sources()
    exe = build(work, files)
    sha = digest(exe.read_bytes())
    available = min(len(host["cpus"]), int(trials.output([exe], "capacity")))
    budget = [int(os.environ.get("LEANOX_MAX_DOMAINS", available)), jobs, available]
    workers = domains(*budget)
    answers = {case: trials.integers(trials.output([exe], "validate", case)) for case in CASES}
    binaries = {side: [exe, arg] for side, arg in zip(PAIR, SIDES, strict=True)}
    comparisons = []
    for j in workers:
        for case in CASES:
            cell = trials.experiment(host["system"], binaries, {}, PAIR, j, case, runs, rounds, answers)
            for sample in cell["samples"]:
                sample["side"] = SIDES[PAIR.index(sample["side"])]
            cell.update(a=SIDES[0], b=SIDES[1])
            publish(work / f"{case}-{j}.json", cell)
            comparisons.append(cell)
    if sha != digest(exe.read_bytes()):
        raise ValueError("changed recall binary")
    report = dict(host=host, workers=workers, budget=budget, runs=runs, rounds=rounds, answers=answers,
                  sources=fingerprint(files), executable=sha, comparisons=comparisons)
    verify(report)
    publish(work / "report.json", report)
    publish(OUT / "recall-bench.json", report)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("-j", type=int, default=8)
    parser.add_argument("--rounds", type=int, default=12)
    parser.add_argument("--runs", type=int, default=16)
    parser.add_argument("--verify", type=Path)
    options = parser.parse_args()
    if options.verify:
        verify(json.loads(options.verify.read_bytes()))
    else:
        run(options.j, options.rounds, options.runs)
