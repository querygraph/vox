"""Interleave fresh proofs, cold builds, repeated builds and offline checks."""
import argparse
import json
from pathlib import Path
import tempfile

import capture
from bench import systems, trials
from check_cost import timed
from projects import BUILDS
import module_api

OPERATIONS = ("prove", "cold", "warm", "serial", "verify")
PROOF = ("format", "sources", "driver", "capture", "targets", "claims", "statements",
         "kernels", "axioms", "library", "binaries")


def collect(root, rounds, name):
    machine = systems.machine()
    host = machine["system"]
    sources = capture.inputs()
    command = Path("aurox/vox").resolve()
    program = BUILDS[name]
    args = program.arguments(program.folder.resolve())
    store = root / "builds"
    observations = []
    fingerprints = set()

    def check(result):
        actual = Path(result["directory"])
        record = json.loads((actual / "result.json").read_bytes())
        if (record["kernels"] != ["new", "proved"] or record["axioms"]
                or record["claims"] != program.claims or result["claims"] != record["claims"]):
            raise ValueError("wrong proof")
        native = {p: v for p, v in record["native"].items() if p.endswith((".o", ".cmx", ".cmi"))}
        if record["format"] == "vox-module-1":
            keys = ("code", "model", *(("written",) if "written" in record else ()))
        elif record["format"] == "vox-link-1":
            keys = ("modules", "operations", "hypotheses")
        else:
            keys = ("modules", "target", "wraps", "written")
            if program.runtime and "parallel" not in record:
                raise ValueError("missing scheduler evidence")
        if program.proof_format and record["format"] != program.proof_format:
            raise ValueError("wrong proof format")
        for field, value in module_api.conditions(record).items():
            if result.get(field) != value:
                raise ValueError("changed conditions on a build or verification")
            keys = (*keys, field)
        current = {k: record[k] for k in (*PROOF, *keys)}
        fingerprints.add(capture.identity(dict(current, native=native)))
        if len(fingerprints) != 1:
            raise ValueError("different proofs or native builds across trials")

    _, seed = timed(host, command, ["build", *args, "--out", store, "-j", "4"])
    if seed["reused"]:
        raise ValueError("expected a new build")
    check(seed)
    for i in range(rounds):
        start = (i // 2) % len(OPERATIONS)
        order = OPERATIONS[start:] + OPERATIONS[:start]
        for operation in reversed(order) if i % 2 else order:
            if operation == "verify":
                call = ["verify", "--module", *args, seed["directory"]]
            elif operation == "prove":
                call = ["prove", *args, "--out", root / f"proof-{i}", "-j", "4"]
            else:
                dest = root / f"cold-{i}" if operation == "cold" else store
                jobs = "1" if operation == "serial" else "4"
                call = ["build", *args, "--out", dest, "-j", jobs]
            metrics, result = timed(host, command, call)
            expected = operation in ("serial", "warm")
            if (result.get("reused", False) != expected
                    or result.get("key", seed["key"]) != seed["key"]
                    or (expected and result["directory"] != seed["directory"])):
                raise ValueError("unexpected cache decision")
            check(result)
            observations.append(dict(side=operation, round=i + 1, metrics=metrics))
            print(i + 1, operation, f"{metrics['seconds']:.3f}s", flush=True)
    if capture.inputs() != sources:
        raise ValueError("driver inputs changed")
    pairs = [("prove", op) for op in ("cold", "warm", "verify")] + [("serial", "warm")]
    summary = {a + "-" + b: trials.summarize(observations, (a, b), rounds) for a, b in pairs}
    return dict(host=machine, program=name, rounds=rounds, proof=fingerprints.pop(), store=seed["key"],
                sources=capture.identity(capture.fingerprint(sources)),
                measurements=observations, summary=summary)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--program", choices=BUILDS, default="circuit")
    parser.add_argument("--rounds", type=int, default=10)
    args = parser.parse_args()
    if args.output.exists() or args.rounds < 2 or args.rounds % 2:
        parser.error("choose a new file and a positive even number of rounds")
    with tempfile.TemporaryDirectory(prefix="vox-build-bench-") as folder:
        result = collect(Path(folder).resolve(), args.rounds, args.program)
    with args.output.open("x") as out:
        json.dump(result, out, indent=2, sort_keys=True)
        out.write("\n")
