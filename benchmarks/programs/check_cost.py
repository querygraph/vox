"""Compare fresh compiler readers. The client is always the same native build."""
import argparse
import json
import os
from pathlib import Path
import subprocess
import tempfile
import time

import capture
from bench import systems, trials
from bench.stats import paired

HERE = Path("examples/programs")
CHOICES = ("exe", "bc")
FIELDS = ("seconds", "cpu", "peakBytes", "instructions")


def prepare(root, sources, mode):
    target = Path("vox/module_build.py")
    marker = b'READER = "vox/inspect.bc"'
    if sources[target].count(marker) != 1 or mode not in CHOICES:
        raise ValueError("check the reader choice")
    contents = sources[target].replace(marker, f'READER = "vox/inspect.{mode}"'.encode())
    capture.write_snapshot(root, {**sources, target: contents})
    command = root / "aurox/vox"
    command.chmod(0o755)
    return command


def timed(host, command, arguments, *, timeout=180):
    timer = ["/usr/bin/time", *(["-l"] if host == "Darwin" else ["-f", "peak %M"])]
    env = dict(os.environ, LC_ALL="C", VOX_JOBS="4")
    env.pop("PYTHONPATH", None)
    begin, cpu = time.perf_counter(), trials.usage()
    result = subprocess.run([*timer, command, *arguments, "--json"], cwd=command.parents[1],
                            capture_output=True, env=env, timeout=timeout)
    elapsed, used = time.perf_counter() - begin, trials.usage() - cpu
    if result.returncode:
        raise ValueError(f"failed {arguments[0]}: {result.stdout[:1300]} {result.stderr[:500]}")
    counters = trials.parse_metrics(result.stderr.decode(), host, True)
    return dict(seconds=elapsed, cpu=used, **counters), json.loads(result.stdout)


def run(host, command, operation, client, output):
    args = [operation, client]
    if operation == "prove":
        args.extend(["-j", "4", "--out", output])
    metrics, fields = timed(host, command, args)
    if operation == "model":
        if fields["proof"]:
            raise ValueError("a model was marked as proved")
        record = fields
    else:
        if fields["axioms"] or fields["kernels"] != ["new", "proved"]:
            raise ValueError("incomplete proof")
        record = {k: fields[k] for k in ("code", "model", "targets", "statements", "capture")}
    return metrics, capture.identity(record)


def collect(root, rounds):
    machine = systems.machine()
    sources = capture.inputs()
    tools = {k: prepare(root / k, sources, k) for k in CHOICES}
    # Repeat the V9 workload with the inferred interface, even when
    # the examples directory also contains a V10 signature.
    files = [HERE / "signals.ml", HERE / "signals.antt"]
    client = root / "signals.ml"
    for file in files:
        (root / file.name).write_bytes(file.read_bytes())
    original = {p.name: capture.digest(p.read_bytes()) for p in files}
    summary, measurements = {}, []
    for step in ("model", "prove"):
        identities = set()
        for index in range(rounds):
            order = CHOICES if index % 2 == 0 else reversed(CHOICES)
            for mode in order:
                output = root / f"proof-{mode}-{index}"
                stats, identity = run(machine["system"], tools[mode], step, client, output)
                identities.add(identity)
                if len(identities) != 1:
                    raise ValueError("reader disagreement")
                measurements.append(dict(operation=step, reader=mode, pair=index, **stats))
                print(step, index, mode, f"{stats['seconds']:.3f}s", flush=True)
        pairs = {}
        for key in FIELDS:
            a, b = [[r[key] for r in measurements if r["operation"] == step and r["reader"] == mode]
                    for mode in CHOICES]
            pairs[key] = paired(a, b) if None not in a + b else None
        summary[step] = dict(identity=identities.pop(), metrics=pairs)
        print(step, pairs, flush=True)
    if sources != capture.inputs() or original != {p.name: capture.digest(p.read_bytes()) for p in files}:
        raise ValueError("inputs changed during run")
    return dict(host=machine, rounds=rounds, sources=capture.identity(capture.fingerprint(sources)),
                client=original, measurements=measurements, summary=summary)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--rounds", type=int, default=6)
    args = parser.parse_args()
    if args.output.exists() or args.rounds < 2 or args.rounds % 2:
        parser.error("choose a new file and a positive even number of rounds")
    with tempfile.TemporaryDirectory(prefix="vox-author-cost-") as directory:
        result = collect(Path(directory).resolve(), args.rounds)
    with args.output.open("x") as out:
        json.dump(result, out, indent=2, sort_keys=True)
        out.write("\n")
