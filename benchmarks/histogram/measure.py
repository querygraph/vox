"""Locate costs by observing the scheduler passed to Histogram.Make."""
import argparse
from collections import Counter
import os
from pathlib import Path
from statistics import median
import subprocess
import tempfile
import time

from bench import systems, trials
from bench.runtime import domains
from bench.stats import paired
from capture import OUT, digest, fingerprint, publish, write_snapshot

HERE = Path("benchmarks/histogram")
MODES = ("fresh", "reuse", "trace-fresh", "trace-reuse")
FIELDS = ("total", "read", "before", "window", "after", "probe", "reduce",
          "write", "flush", "other", "effort", "domains")


def sources():
    files = [Path("dune-project"), *Path("aurox").glob("*.ml*"),
             *(Path("aurox") / k for k in ("dune", "dune-project", "vox", "vox.json"))]
    return {**{p: p.read_bytes() for p in files},
            **{Path("diag") / k: (HERE / (k if k != "dune" else "dune.in")).read_bytes()
               for k in ("phases.ml", "clock.c", "dune")}}


def trial(program, mode, jobs, runs, path, expected):
    start = time.perf_counter_ns()
    p = subprocess.run([program, mode, str(jobs), str(runs), path],
                       capture_output=True, check=True, timeout=180)
    elapsed = time.perf_counter_ns() - start
    if trials.integers(p.stdout) != expected * runs:
        raise ValueError("histogram differs from independent byte counts")
    values = dict(zip(FIELDS, map(int, p.stderr.split()), strict=True))
    return dict(mode=mode, process=elapsed, **values)


def order(r):
    # Rotate by one pair, then reverse within each pair, over four rounds.
    a, b, c, d = MODES
    return ((a, b, c, d), (d, c, b, a), (c, d, a, b), (b, a, d, c))[r % 4]


def summarize(rows, jobs, runs, rounds):
    if [(s["round"], s["mode"]) for s in rows] != [
            (r, m) for r in range(rounds + 1) for m in order(r)]:
        raise ValueError("missing or misordered phase samples")
    for row in rows:
        if (any(row[key] < 0 for key in FIELDS)
                or not 0 < row["total"] <= row["process"]
                or row["total"] != sum(row[k] for k in FIELDS[1:10])):
            raise ValueError("inconsistent phase clock")
        if row["mode"].startswith("trace-"):
            if (not runs <= row["domains"] <= jobs * runs or row["window"] == 0
                    or not 0 < row["effort"] <= jobs * row["window"]):
                raise ValueError("invalid worker coverage")
        elif any(row[k] for k in (*FIELDS[2:8], "effort", "domains")):
            raise ValueError("control includes callback probes")

    def series(mode, key):
        return [s[key] for s in rows if s["round"] and s["mode"] == mode]

    medians = {m: {k: median(series(m, k)) for k in (*FIELDS, "process")} for m in MODES}
    pairs = {a + "/" + b: {k: paired(series(a, k), series(b, k))
                           for k in ("total", "process")}
             for a, b in (MODES[:2], MODES[2:], MODES[::2], MODES[1::2])}
    return dict(medians=medians, pairs=pairs)


def run(jobs, rounds, runs):
    if min(jobs, runs, rounds) < 1:
        raise ValueError("positive job, run and round counts required")
    OUT.mkdir(parents=True, exist_ok=True)
    host, snapshot = systems.machine(), sources()
    root = Path(tempfile.mkdtemp(prefix="phases-", dir=OUT)).resolve()
    print("Histogram phase probes", root, flush=True)
    write_snapshot(root, snapshot)
    subprocess.run(["dune", "build", "--root", ".", "--profile=release", "--cache=disabled",
                    "-j", str(jobs), "diag/phases.exe"], cwd=root, check=True)
    program = root / "_build/default/diag/phases.exe"
    binary = digest(program.read_bytes())
    cpus = len(host["cpus"])
    workers = domains(int(os.getenv("LEANOX_MAX_DOMAINS", cpus)), jobs, cpus)
    files = systems.data_files(root)
    inputs = {k: digest(files[k].read_bytes()) for k in trials.HISTOGRAMS}
    data = []
    for case in trials.HISTOGRAMS:
        path = files[case]
        counts = Counter(path.read_bytes())
        expected = [counts[i] for i in range(256)]
        for j in workers:
            rows = [dict(round=r, **trial(program, mode, j, runs, path, expected))
                    for r in range(rounds + 1) for mode in order(r)]
            results = summarize(rows, j, runs, rounds)
            cell = dict(workload=case, jobs=j, samples=rows, results=results)
            publish(root / f"{case}-{j}.json", cell)
            data.append(cell)
            for m in MODES[2:]:
                v = results["medians"][m]
                splits = " ".join(f"{k} {v[k]/1e6:.2f}" for k in FIELDS[1:10])
                print(f"{case} {j} {m} ms {splits}", flush=True)
            pair = results["pairs"]["fresh/reuse"]["total"]
            print(f"reuse/fresh {pair['ratio']:.3f} paired", flush=True)
    if (sources() != snapshot or binary != digest(program.read_bytes())
            or any(inputs[k] != digest(files[k].read_bytes()) for k in inputs)):
        raise ValueError("sources, program or data changed during measurement")
    report = dict(host=host, inputs=inputs, executable=binary, workers=workers, runs=runs,
                  rounds=rounds, sources=fingerprint(snapshot), comparisons=data)
    publish(root / "report.json", report)
    publish(OUT / "phases.json", report)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("-j", type=int, default=8)
    parser.add_argument("--rounds", type=int, default=8)
    parser.add_argument("--runs", type=int, default=16)
    args = parser.parse_args()
    run(args.j, args.rounds, args.runs)
