"""Measure an authorized read using the installed TypeSec and Vox libraries."""
import argparse
import json
import math
from pathlib import Path
from statistics import median
import subprocess
import tempfile

from bench import systems, trials
from bench.stats import paired
from capture import digest, fingerprint, publish

HERE = Path("benchmarks/recall")
LIBRARIES = {"aurox": "0.3.0", "typesec": "1.1.0", "typesec.memory": "1.1.0",
             "typesec.vox": "1.1.0"}
DENSITIES = ("sparse", "public")
BATCH = {"full": 8, "ranked": 32, "store": 8, "freeze": 32, "search": 128}
METER = Path("vox/bench/native.ml")


def inputs():
    return {p: p.read_bytes() for p in
            (HERE / "vault.ml", HERE / "vault.py", METER, Path("vox/capture.py"),
             *(Path("vox/bench") / f for f in ("trials.py", "systems.py", "stats.py")))}


def installed():
    result = {}
    for package, required in LIBRARIES.items():
        info = systems.command("ocamlfind", "query", "-predicates", "native",
                               "-format", "%v,%a,%d", package)
        version, archive, root = info.split(",", 2)
        if version != required:
            raise ValueError(f"expected {package} {required}, found {version}")
        files = [Path(root) / archive, (Path(root) / archive).with_suffix(".a")]
        result[package] = dict(version=version, files={p.name: digest(p.read_bytes()) for p in files})
    return result


def build(work, sources):
    # Reuse the release benchmark's clock and allocation probe.
    native = sources[METER]
    meter = native[native.index(b"let allocations run ="):native.index(b"let workload ~jobs")]
    (work / "meter.ml").write_bytes(meter)
    (work / "vault.ml").write_bytes(sources[HERE / "vault.ml"])
    subprocess.run(["ocamlfind", "ocamlopt", "-package", ",".join([*LIBRARIES, "unix"]),
                    "-linkpkg", "meter.ml", "vault.ml", "-o", "vault"], check=True, cwd=work)
    return work / "vault"


def validate_counts(jobs, rounds):
    if jobs < 2 or rounds < 2 or rounds % 2:
        raise ValueError("use multiple domains and an even number of paired rounds")


def variants(part, jobs):
    if part in ("store", "freeze"):
        return [("stage", 1)]
    cases = [("vox", 1), ("vox", jobs)]
    return cases if part == "search" else [("plain", 1), *cases]


def schedule(jobs, rounds):
    for index in range(rounds + 1):
        for density in DENSITIES:
            for part, runs in BATCH.items():
                # Rotate through all six orders of the three vaults.
                cases = variants(part, jobs)
                shift = (index // 2) % 3 if len(cases) == 3 else 0
                cases = cases[shift:] + cases[:shift]
                for side, j in cases if index % 2 else reversed(cases):
                    yield dict(round=index, density=density, part=part, side=side, jobs=j, runs=runs)


def collect(binary, machine, jobs, rounds):
    for point in schedule(jobs, rounds):
        case = point["part"] + "-" + point["density"]
        j, runs = point["jobs"], point["runs"]
        program = [binary, point["side"]]
        cmd = [*program, case, str(j), str(runs), "-"]
        metrics = trials.measure(machine, cmd, [8] * runs, False)
        metrics["allocatedBytes"] = trials.allocation_sample(program, j, case, {}, [8])
        print(point["round"], case, point["side"], j, f'{metrics["cpu"]*1000/runs:.3f} ms CPU',
              flush=True)
        yield dict(**point, metrics=metrics)


def verify(data, sources):
    if data["sources"] != fingerprint(sources):
        raise ValueError("different benchmark sources")
    if {k: v["version"] for k, v in data["libraries"].items()} != LIBRARIES:
        raise ValueError("different installed versions")
    jobs, rounds = data["jobs"], data["rounds"]
    validate_counts(jobs, rounds)
    for point, row in zip(schedule(jobs, rounds), data["samples"], strict=True):
        if point != {k: v for k, v in row.items() if k != "metrics"}:
            raise ValueError(f"misplaced sample {point}")
        for name in ("seconds", "cpu", "peakBytes", "allocatedBytes", "processCpu", "processSeconds"):
            if not 0 < row["metrics"][name] < math.inf:
                raise ValueError(f"bad {name} at {point}")


def show(report):
    print("Per request: minimum/median ms, median CPU ms, KiB allocated, process peak MiB")
    for density in DENSITIES:
        for part, runs in BATCH.items():
            reference = None
            for side, j in variants(part, report["jobs"]):
                points = [r["metrics"] for r in report["samples"] if r["round"] > 0
                          and (r["density"], r["part"], r["side"], r["jobs"]) == (density, part, side, j)]
                wall = [s["seconds"] * 1000 / runs for s in points]
                cpu = [s["cpu"] * 1000 / runs for s in points]
                kb = median(s["allocatedBytes"] for s in points) / 1024
                peak = median(s["peakBytes"] for s in points) / 2**20
                ratio = ""
                if reference:
                    rt, rc = (paired(a, b)["ratio"] for a, b in zip(reference, (wall, cpu)))
                    ratio = f"  wall/CPU vs first {rt:.3f}/{rc:.3f}"
                else:
                    reference = wall, cpu
                print(f"{density} {part:6} {side:5} {j} {min(wall):7.3f} {median(wall):7.3f} "
                      f"{median(cpu):7.3f} {kb:7.1f} {peak:6.1f}{ratio}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("file", type=Path)
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--jobs", type=int, default=8)
    parser.add_argument("--rounds", type=int, default=6)
    args = parser.parse_args()
    sources = inputs()
    if args.check:
        data = json.loads(args.file.read_bytes())
    else:
        validate_counts(args.jobs, args.rounds)
        libraries = installed()
        machine = systems.machine()
        with tempfile.TemporaryDirectory(prefix="vox-vault-") as tmp:
            binary = build(Path(tmp), sources)
            data = dict(machine=machine, jobs=args.jobs, rounds=args.rounds, libraries=libraries,
                        sources=fingerprint(sources), binary=digest(binary.read_bytes()),
                        samples=list(collect(binary, machine["system"], args.jobs, args.rounds)))
        if installed() != libraries or inputs() != sources:
            raise ValueError("inputs changed during measurement")
    verify(data, sources)
    if not args.check:
        publish(args.file, data)
    show(data)


if __name__ == "__main__":
    main()
