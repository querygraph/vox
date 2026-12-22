"""Link verified modules into a parallel native client."""
import argparse
from dataclasses import replace
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
from uuid import uuid4

import capture
from cli import VERSION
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
            source = program.folder_for(unit) / (unit + suffix)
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
        kind = "vox-machine-link-1" if len(program.units) == 2 else "vox-parallel-1"
        if proof["format"] != (program.proof_format or kind) or proof["parallel"]["runtime"] != order:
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
    if version != VERSION:
        raise ValueError(f"use the installed Aurox {VERSION} package")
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


def command(binary, program, jobs, count):
    args = [binary, str(jobs), str(count), *program.arguments_at_run]
    if program.runtime:
        return ["env", f"LEANOX_MAX_DOMAINS={max(1, jobs)}", *args]
    return args


def allocated(message):
    # A call may return None before allocating any output.
    match = re.fullmatch(rb"allocated (0|[1-9]\d*)\n", message)
    if not match:
        raise ValueError("missing allocation profile")
    return int(match[1])


def allocation(binary, program):
    profiles = {}
    for jobs in JOBS:
        proc = subprocess.run(command(binary, program, jobs, 0), capture_output=True, check=True, timeout=120)
        if trials.integers(proc.stdout) != program.expected:
            raise ValueError("bad allocation check")
        profiles[str(jobs)] = allocated(proc.stderr)
    return profiles


def compatible(first, second):
    # A pair changes only runtime arguments, never the source or driver.
    a, b = WORKLOADS[first], WORKLOADS[second]
    return ("straight" not in (first, second) and a.arguments_at_run != b.arguments_at_run
            and replace(a, arguments_at_run=b.arguments_at_run, expected=b.expected) == b)


def schedule(names, rounds):
    for index in range(rounds):
        shift = index // 2 % len(JOBS)
        order = JOBS[shift:] + JOBS[:shift]
        for jobs in (reversed(order) if index % 2 else order):
            for name in (reversed(names) if index % 2 else names):
                yield index + 1, jobs, name


def sample(binary, cpu, rounds, repetitions, names):
    results = {name: dict(allocation=allocation(binary, WORKLOADS[name]), measurements=[])
               for name in names}
    if len(names) == 2:
        pair = dict(id=uuid4().hex, workloads=names)
        for data in results.values():
            data["pair"] = pair
    for sequence, (index, jobs, name) in enumerate(schedule(names, rounds)):
        program = WORKLOADS[name]
        run = command(binary, program, jobs, repetitions)
        metrics = trials.measure(cpu, run, program.expected, False)
        results[name]["measurements"].append(dict(side=jobs, round=index, sequence=sequence, metrics=metrics))
        print(index, name, jobs, round(metrics["seconds"] * 1e3 / repetitions, 3), flush=True)
    for data in results.values():
        rows = data["measurements"]
        data["summary"] = {str(j): trials.summarize(rows, (0, j), rounds) for j in JOBS[1:]}
    return results


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--program", choices=WORKLOADS, default="forest")
    parser.add_argument("--pair", nargs=2, metavar=("WORKLOAD", "FILE"),
                        help="alternate two argument sets using one checked executable")
    parser.add_argument("--rounds", type=int, default=12)
    parser.add_argument("--runs", type=int, default=16)
    args = parser.parse_args()
    outputs = {args.program: args.output}
    if args.pair:
        name, path = args.pair
        if name not in WORKLOADS or not compatible(args.program, name):
            parser.error("choose two different sets of arguments to the same program")
        outputs[name] = Path(path)
    paths = {p.resolve() for p in outputs.values()}
    if (len(paths) != len(outputs) or any(p.exists() for p in paths)
            or args.rounds < 2 or args.rounds % 2 or args.runs < 1):
        parser.error("choose new files, a positive even round count and positive runs")
    machine = systems.machine()
    with tempfile.TemporaryDirectory(prefix="vox-trees-") as directory:
        binary, build = executable(Path(directory).resolve(), args.program)
        results = sample(binary, machine["system"], args.rounds, args.runs, list(outputs))
    for name, file in outputs.items():
        program = WORKLOADS[name]
        with file.open("x") as out:
            json.dump(dict(**results[name], build=dict(build, workload=name), rounds=args.rounds,
                           runs=args.runs, host=machine, expected=program.expected,
                           arguments=program.arguments_at_run), out, indent=2, sort_keys=True)
            out.write("\n")
