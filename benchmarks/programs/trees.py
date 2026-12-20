"""Link verified modules into a parallel native client."""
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
from projects import WORKLOADS

HERE = Path("benchmarks/programs")
TIMING = Path("benchmarks/first")
JOBS = (0, 1, 2, 4, 8)


def prove(root, workload):
    directory = root / "application"
    directory.mkdir()
    program = WORKLOADS[workload]
    driver, units = HERE / program.driver, program.units
    for unit in units:
        for suffix in (".ml", ".mli", ".antt"):
            source = program.folder / (unit + suffix)
            if source.is_file():
                shutil.copyfile(source, directory / source.name)
    if workload == "straight":
        (directory / "polarity.ml").write_text("let convert (b : bool) = b\n")
    inputs = program.arguments(directory)
    checked = root / "proof"
    proof = json.loads(subprocess.check_output(
        ["vox", "prove", *inputs, "--out", checked, "--json", "-j", "4"]))
    repeated = json.loads(subprocess.check_output(
        ["vox", "verify", "--module", *inputs, checked, "--json"]))
    if (proof != repeated or proof["claims"] != program.claims
            or proof["axioms"] or proof["kernels"] != ["new", "proved"]):
        raise ValueError("missing proof")
    return directory, driver, units, proof


def runtime(program, directory, checked, proof):
    if program.runtime:
        order = [unit + ".cmx" for unit in program.runtime]
        if proof["format"] != "vox-parallel-1" or proof["parallel"]["runtime"] != order:
            raise ValueError("wrong checked runtime")
        objects = {}
        for unit in program.runtime:
            for suffix in (".cmx", ".cmi", ".o"):
                name = unit + suffix
                objects[name] = proof["native"][name]
                if suffix != ".o":
                    shutil.copyfile(checked / name, directory / name)
        return "unix", dict(runtime=objects)
    version = systems.command("ocamlfind", "query", "-format", "%v", "aurox")
    if version != "0.3.0":
        raise ValueError("use the installed Aurox 0.3.0 package")
    mode = Path(systems.command("ocamlfind", "query", "aurox"))
    return "unix,aurox", dict(aurox=version, archive=capture.digest((mode / "aurox.a").read_bytes()))


def executable(root, workload):
    directory, driver, units, proof = prove(root, workload)
    checked = root / "proof"
    program = WORKLOADS[workload]
    packages, library = runtime(program, directory, checked, proof)
    # Compile the caller independently. Only the runtime interfaces
    # and optimizer metadata can be visible to both compilations.
    env = os.environ.copy()
    env.pop("OCAMLPARAM", None)
    native_objects = {}
    for unit in units:
        for suffix in (".mli", ".ml"):
            name = unit + suffix
            if (directory / name).is_file():
                subprocess.run(["ocamlopt.opt", "-O3", "-bin-annot", "-c", name],
                               cwd=directory, env=env, check=True)
        for suffix in (".o", ".cmx", ".cmi"):
            name = unit + suffix
            if (directory / name).read_bytes() != (checked / name).read_bytes():
                raise ValueError("different native build of " + name)
            native_objects[name] = proof["native"][name]
    target = root / "client"
    target.mkdir()
    shared = [TIMING / "clock.c", TIMING / "timing.ml", HERE / "runner.ml", driver]
    for path in shared:
        shutil.copyfile(path, target / path.name)
    native = Path("vox/bench/native.ml")
    meter = native.read_bytes()
    (target / "meter.ml").write_bytes(
        meter[meter.index(b"let allocations run ="):meter.index(b"let measure run runs =")])
    subprocess.run(["ocamlfind", "ocamlopt", "-O3", "-package", packages,
                    "-linkpkg", "-I", checked, *(checked / (unit + ".cmx") for unit in (*program.runtime, *units)),
                    *(path.name for path in shared[:2]), "meter.ml", "runner.ml", driver.name,
                    "-o", "run"], cwd=target, env=env, check=True)
    binary = target / "run"
    return binary, dict(**library,
                        native=native_objects, statements=proof["statements"], workload=workload,
                        code=proof.get("code", proof.get("modules")), driver=proof["driver"],
                        sources=proof["sources"], executable=capture.digest(binary.read_bytes()),
                        harness=capture.fingerprint({p: p.read_bytes() for p in [*shared, native]}))


def sample(binary, cpu, rounds, repetitions, program):
    def run(jobs, count):
        command = [binary, str(jobs), str(count), *program.arguments_at_run]
        if program.runtime:
            return ["env", f"LEANOX_MAX_DOMAINS={max(1, jobs)}", *command]
        return command

    expected = program.expected
    profiles = {}
    rows = []
    for jobs in JOBS:
        proc = subprocess.run(run(jobs, 0), capture_output=True, check=True, timeout=120)
        if trials.integers(proc.stdout) != expected:
            raise ValueError("bad allocation check")
        match = re.fullmatch(rb"allocated ([1-9]\d*)\n", proc.stderr)
        if not match:
            raise ValueError("missing allocation profile")
        profiles[str(jobs)] = int(match[1])
    for index in range(rounds):
        shift = index // 2 % len(JOBS)
        order = JOBS[shift:] + JOBS[:shift]
        for jobs in (reversed(order) if index % 2 else order):
            metrics = trials.measure(cpu, run(jobs, repetitions), expected, False)
            rows.append(dict(side=jobs, round=index + 1, metrics=metrics))
            print(index + 1, jobs, round(metrics["seconds"] * 1e3 / repetitions, 3), flush=True)
    summary = {str(j): trials.summarize(rows, (0, j), rounds) for j in JOBS[1:]}
    return dict(allocation=profiles, measurements=rows, summary=summary)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--program", choices=WORKLOADS, default="forest")
    parser.add_argument("--rounds", type=int, default=12)
    parser.add_argument("--runs", type=int, default=16)
    args = parser.parse_args()
    if args.output.exists() or args.rounds < 2 or args.rounds % 2 or args.runs < 1:
        parser.error("choose a new file, a positive even round count and positive runs")
    machine = systems.machine()
    with tempfile.TemporaryDirectory(prefix="vox-trees-") as directory:
        program = WORKLOADS[args.program]
        binary, build = executable(Path(directory).resolve(), args.program)
        result = sample(binary, machine["system"], args.rounds, args.runs, program)
    with args.output.open("x") as out:
        json.dump(dict(**result, build=build, rounds=args.rounds, runs=args.runs,
                       host=machine, expected=program.expected, arguments=program.arguments_at_run), out, indent=2, sort_keys=True)
        out.write("\n")
