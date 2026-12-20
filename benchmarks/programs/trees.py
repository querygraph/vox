"""Link a verified recursive function into a parallel native client."""
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

import capture
from bench import systems, trials

DRIVER = Path("benchmarks/programs/forest.ml")
CLIENT = Path("examples/programs")
TIMING = Path("benchmarks/first")
JOBS = (0, 1, 2, 4, 8)
EXPECTED = [1024, 8]


def executable(root):
    checked = root / "proof"
    shapes = (CLIENT / "shapes.ml").resolve()
    proof = json.loads(subprocess.check_output(
        ["vox", "prove", shapes, "--out", checked, "--json", "-j", "4"]))
    repeated = json.loads(subprocess.check_output(
        ["vox", "verify", "--module", shapes, checked, "--json"]))
    if proof != repeated or set(proof["claims"]) != {"law_mirror", "law_rightmost"}:
        raise ValueError("missing proof")
    version = systems.command("ocamlfind", "query", "-format", "%v", "aurox")
    if version != "0.3.0":
        raise ValueError("use the installed Aurox 0.3.0 package")
    mode = Path(systems.command("ocamlfind", "query", "aurox"))
    # Compile the exact same source independently, with no Vox step.
    shutil.copyfile(shapes, root / "shapes.ml")
    env = os.environ.copy()
    env.pop("OCAMLPARAM", None)
    subprocess.run(["ocamlopt.opt", "-O3", "-bin-annot", "-c", "shapes.ml"],
                   cwd=root, env=env, check=True)
    for ext in (".o", ".cmx", ".cmi"):
        name = "shapes" + ext
        if (root / name).read_bytes() != (checked / name).read_bytes():
            raise ValueError("different native build of " + name)
    target = root / "client"
    target.mkdir()
    shared = [TIMING / "clock.c", TIMING / "timing.ml", DRIVER]
    for path in shared:
        shutil.copyfile(path, target / path.name)
    native = Path("vox/bench/native.ml")
    meter = native.read_bytes()
    (target / "meter.ml").write_bytes(
        meter[meter.index(b"let allocations run ="):meter.index(b"let measure run runs =")])
    subprocess.run(["ocamlfind", "ocamlopt", "-O3", "-package", "unix,aurox",
                    "-linkpkg", "-I", checked, checked / "shapes.cmx",
                    "clock.c", "timing.ml", "meter.ml", "forest.ml", "-o", "run"],
                   cwd=target, env=env, check=True)
    binary = target / "run"
    return binary, dict(aurox=version, archive=capture.digest((mode / "aurox.a").read_bytes()),
                        native=proof["native"]["shapes.o"], statements=proof["statements"],
                        code=proof["code"], driver=proof["driver"], sources=proof["sources"],
                        executable=capture.digest(binary.read_bytes()),
                        harness=capture.fingerprint({p: p.read_bytes() for p in [*shared, native]}))


def sample(binary, cpu, rounds, repetitions):
    profiles = {}
    rows = []
    for jobs in JOBS:
        proc = subprocess.run([binary, str(jobs), "0"], capture_output=True, check=True, timeout=120)
        if trials.integers(proc.stdout) != EXPECTED:
            raise ValueError("bad allocation check")
        match = re.fullmatch(rb"allocated ([1-9]\d*)\n", proc.stderr)
        if not match:
            raise ValueError("missing allocation profile")
        profiles[str(jobs)] = int(match[1])
    for index in range(rounds):
        shift = index // 2 % len(JOBS)
        order = JOBS[shift:] + JOBS[:shift]
        for jobs in (reversed(order) if index % 2 else order):
            metrics = trials.measure(cpu, [binary, str(jobs), str(repetitions)], EXPECTED, False)
            rows.append(dict(side=jobs, round=index + 1, metrics=metrics))
            print(index + 1, jobs, round(metrics["seconds"] * 1e3 / repetitions, 3), flush=True)
    summary = {str(j): trials.summarize(rows, (0, j), rounds) for j in JOBS[1:]}
    return dict(allocation=profiles, measurements=rows, summary=summary)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--rounds", type=int, default=12)
    parser.add_argument("--runs", type=int, default=16)
    args = parser.parse_args()
    if args.output.exists() or args.rounds < 2 or args.rounds % 2 or args.runs < 1:
        parser.error("choose a new file, a positive even round count and positive runs")
    machine = systems.machine()
    with tempfile.TemporaryDirectory(prefix="vox-trees-") as directory:
        binary, build = executable(Path(directory).resolve())
        result = sample(binary, machine["system"], args.rounds, args.runs)
    with args.output.open("x") as out:
        json.dump(dict(**result, build=build, rounds=args.rounds, runs=args.runs,
                       host=machine, expected=EXPECTED), out, indent=2, sort_keys=True)
        out.write("\n")
