"""Measure identical objects across builds, then compare complete applications."""
import argparse
import os
from pathlib import Path
import tempfile

from bench import systems, trials
from capture import FLAGS, OUT, digest, fingerprint, publish

PAIR = ("plain", "observed")


def domains(budget, requested, available):
    if min(budget, requested, available) <= 0:
        raise ValueError("domain counts must be positive")
    limit = min(budget, available)
    return sorted({1, min(requested, limit), limit})


def artifacts(binaries):
    return {name: digest(path.read_bytes()) for name, (path,) in binaries.items()}


def harness():
    return fingerprint({path: path.read_bytes() for path in systems.HERE.iterdir()
                        if path.suffix in {".py", ".ml", ".cpp"} or path.name == "dune"})


def run(jobs, rounds, runs, applications_only):
    if min(jobs, rounds, runs) < 1:
        raise ValueError("positive jobs, runs and rounds required")
    os.environ.update(VOX_RUNTIME_BENCH="1", VOX_JOBS=str(jobs))
    OUT.mkdir(parents=True, exist_ok=True)
    root = Path(tempfile.mkdtemp(prefix="runtime-", dir=OUT)).resolve()
    print("Runtime experiment:", root, flush=True)
    snapshot, scripts = systems.source_files(), harness()
    host = systems.machine()
    files = systems.data_files(root)
    inputs = {k: dict(bytes=p.stat().st_size, sha256=digest(p.read_bytes())) for k, p in files.items()}
    trees = {k: systems.build(root/k, snapshot, jobs, k == "observed") for k in PAIR}
    objects = systems.components(trees)
    binaries = {k: [tree / systems.PROGRAM] for k, tree in trees.items()}
    code = {systems.text_digest(p, host["system"]) for (p,) in binaries.values()}
    if len(code) != 1:
        raise ValueError("The two executables differ in their native text section")
    print("Identical .cmx, .o and executable text", next(iter(code)), flush=True)
    cpp, compiler = systems.cpp(root)
    binaries["cpp"] = [cpp]
    if "VOX_RATTLE_HISTOGRAM" in os.environ:
        if host["system"] != "Linux" or host["machine"] != "x86_64":
            raise ValueError("The Rattle binary must run on the same Linux x86-64 host")
        binaries["rattle"] = [Path(os.environ["VOX_RATTLE_HISTOGRAM"]).resolve(strict=True)]
    executables = artifacts(binaries)
    available = int(trials.output(binaries["plain"], "capacity"))
    limit = int(os.environ.get("LEANOX_MAX_DOMAINS", available))
    workers = domains(limit, jobs, min(len(host["cpus"]), available))
    expected = trials.expected_results(binaries["plain"], files)
    checks = trials.validate(binaries, files, workers, expected)
    print(f"Validated {', '.join(binaries)} at {workers} domains", flush=True)

    def experiment(names, case, j):
        return trials.experiment(host["system"], binaries, files, names, j,
                                 case, runs, rounds, expected)

    tests = [] if applications_only else [(PAIR, trials.NATIVE)]
    tests += [((k, "observed"), trials.HISTOGRAMS) for k in binaries if k not in PAIR]
    results = []
    for names, cases in tests:
        for j in workers:
            for case in cases:
                cell = experiment(names, case, j)
                results.append(cell)
                publish(root / f"{names[0]}-{j}-{case}.json", cell)

    if (systems.source_files() != snapshot or scripts != harness() or artifacts(binaries) != executables
            or any(inputs[k]["sha256"] != digest(p.read_bytes()) for k, p in files.items())):
        raise ValueError("runtime sources, inputs or binaries changed during measurement")
    if objects != systems.components(trees):
        raise ValueError("runtime objects changed")
    report = dict(host=host, requestedJobs=jobs, workers=workers, rounds=rounds, runs=runs,
                  inputs=inputs, harness=scripts, annotationFlags=FLAGS, objects=objects,
                  executableText=next(iter(code)), executables=executables, cpp=compiler,
                  sources={str(k): digest(v) for k, v in snapshot.items()
                           if k.parts[0] in {"lib", "aurox"} and k.suffix in {".ml", ".mli"}},
                  checks=checks, expected=expected, comparisons=results)
    publish(root / "report.json", report)
    target = OUT / ("applications.json" if applications_only else "runtime.json")
    publish(target, report)
    print("Verified report", target)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("-j", type=int, default=8)
    parser.add_argument("--rounds", type=int, default=6)
    parser.add_argument("--runs", type=int, default=16, help="repetitions per timed process")
    parser.add_argument("--applications-only", action="store_true")
    args = parser.parse_args()
    run(args.j, args.rounds, args.runs, args.applications_only)
