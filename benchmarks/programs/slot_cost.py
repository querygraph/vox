"""Compare native arrays across two source trees with the same client contracts."""
import argparse
from contextlib import contextmanager
from dataclasses import replace
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

import capture
import contracts
from bench import systems, trials
from projects import WORKLOADS
import trees

SIDES = ("before", "after")
CLIENTS = (("lines", "paint"), ("ticks", "fetch"))
EXTRA = ("tiny", "skew", "option", "float", "sparse", "dense")
DRIVER = trees.HERE / "slot_probes.ml"


EXPECTED_CHANGES = {
    "lib/parallel.ml", "aurox/parallel.ml", "aurox/parallel_test.ml",
    "vox/slots.ml", "vox/worker.ml", "vox/mutations.py", "vox/contracts.py",
    "vox/contracts.lock.json", "vox/machine_parallel.py", "vox/proofs/Slots.antt",
}


def check_sources(changes):
    if (set(changes) != EXPECTED_CHANGES or changes["aurox/parallel.ml"] != changes["lib/parallel.ml"]
            or any(not a or not b or a == b for a, b in changes.values())):
        raise ValueError("choose the two sources immediately before and after the storage change")


@contextmanager
def checkout(source, scratch):
    home, path = Path.cwd(), os.environ.copy()
    try:
        os.chdir(source)
        os.environ.update(PATH=str(source / "aurox") + os.pathsep + path["PATH"],
                          PYTHONPATH=str(source / "vox"), VOX_OUT=str(scratch))
        os.environ.pop("VOX_AUROX", None)
        yield
    finally:
        os.chdir(home)
        os.environ.clear()
        os.environ.update(path)


def probes(directory):
    # Link the additional probes to the proved runtime. They are native
    # stress tests, outside the supported fragment of the Vox reader.
    target = directory / "client"
    proof = directory / "proof"
    shutil.copyfile(DRIVER, target / DRIVER.name)
    objects = [proof / (u + ".cmx") for u in WORKLOADS["lines"].runtime]
    env = os.environ.copy()
    env.pop("OCAMLPARAM", None)
    subprocess.run(["ocamlfind", "ocamlopt", "-O3", "-package", "unix", "-linkpkg",
                    "-I", proof, *objects, "clock.o", "timing.cmx", "meter.cmx",
                    "runner.cmx", DRIVER.name, "-o", "probe"],
                   cwd=target, check=True, env=env)
    return target / "probe"


def build(source, root):
    records, binaries = {}, {}
    with checkout(source, root / "_build"):
        inputs = capture.fingerprint(capture.inputs())
        for names in CLIENTS:
            first, second = names
            directory = root / first
            directory.mkdir(parents=True)
            if not trees.compatible(*names):
                raise ValueError("client arguments no longer share a binary")
            binary, record = trees.executable(directory, first)
            binaries[first] = binaries[second] = binary
            proof = json.loads((directory / "proof/result.json").read_bytes())
            record["calls"] = proof["parallel"]["calls"]
            record["assumptions"] = proof["parallel"]["assumptions"]
            record["tools"] = {k: proof[k] for k in ("binaries", "target", "library", "rattle")}
            records[first] = record
        if inputs != capture.fingerprint(capture.inputs()):
            raise ValueError("source changed during proof")
    probe = probes(root / "lines")
    binaries.update(dict.fromkeys(EXTRA, probe))
    return inputs, binaries, dict(clients=records, probes=capture.file_digest(probe),
                                  harness=capture.file_digest(DRIVER))


def compare(a, b):
    for name, _ in CLIENTS:
        old, new = (rev["clients"][name] for rev in (a, b))
        for key in ("statements", "calls", "tools", "sources", "harness"):
            if old[key] != new[key]:
                raise ValueError(f"different {name} {key}")
        for key in ("native", "runtime"):
            if interfaces(old[key]) != interfaces(new[key]):
                raise ValueError(f"different {name} {key} interfaces")
        first, second = old["code"], new["code"]
        changed = {f for f in first.keys() | second.keys() if first.get(f) != second.get(f)}
        if changed != {"Code/Parallel.antt"}:
            raise ValueError(f"different {name} proof inputs: {changed}")
        assumptions = new["assumptions"].copy()
        for requirement in contracts.SLOT_ASSUMPTIONS:
            assumptions.remove(requirement)
        if assumptions != old["assumptions"]:
            raise ValueError("changed an earlier runtime assumption")
        obj = "aurox__Parallel.o"
        if old["runtime"][obj] == new["runtime"][obj]:
            raise ValueError("need different native schedulers")
    if a["harness"] != b["harness"]:
        raise ValueError("different native probes")


def interfaces(objects):
    return {k: v for k, v in objects.items() if k.endswith(".cmi")}


def workloads():
    tasks = {key: WORKLOADS[key] for names in CLIENTS for key in names}
    for i, key in enumerate(EXTRA):
        tasks[key] = replace(WORKLOADS["lines"], arguments_at_run=(str(i),), expected=[65536, i])
    return tasks


def collect(root, before, rounds, runs):
    host = systems.machine()
    sources, binaries, builds = {}, {}, {}
    for side, directory in zip(SIDES, (before, Path.cwd())):
        sources[side], binaries[side], builds[side] = build(directory, root / side)
    compare(*builds.values())
    a, b = sources.values()
    changes = {k: [a.get(k), b.get(k)] for k in sorted(a.keys() | b.keys()) if a.get(k) != b.get(k)}
    check_sources(changes)
    tasks = workloads()
    profiles = {k: {s: trees.allocation(binaries[s][k], p) for s in SIDES} for k, p in tasks.items()}
    data = {k: {str(j): [] for j in trees.JOBS} for k in tasks}
    sequence = 0
    for index, jobs, key in trees.schedule(list(tasks), rounds):
        program = tasks[key]
        samples = data[key][str(jobs)]
        for arm in SIDES if index % 2 else reversed(SIDES):
            command = trees.command(binaries[arm][key], program, jobs, runs)
            metrics = trials.measure(host["system"], command, program.expected, False)
            samples.append(dict(round=index, side=arm, sequence=sequence, metrics=metrics))
            sequence += 1
        if sequence % (2 * len(tasks)) == 0:
            print(index, jobs, flush=True)
    summary = {k: {j: trials.summarize(v, SIDES, rounds) for j, v in cases.items()}
               for k, cases in data.items()}
    return dict(host=host, builds=builds, changes=changes, rounds=rounds, runs=runs,
                measurements=data, summary=summary, allocation=profiles)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--before", type=Path, required=True)
    parser.add_argument("--rounds", type=int, default=12)
    parser.add_argument("--runs", type=int, default=16)
    args = parser.parse_args()
    if args.output.exists() or args.rounds < 2 or args.rounds % 2 or args.runs < 1:
        parser.error("choose a new file, an even number of rounds and positive runs")
    with tempfile.TemporaryDirectory(prefix="vox-results-") as directory:
        result = collect(Path(directory).resolve(), args.before.resolve(), args.rounds, args.runs)
    with args.output.open("x") as out:
        json.dump(result, out, indent=2, sort_keys=True)
        out.write("\n")
