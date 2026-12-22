"""Compare two editor workers on identical code edits and mistakes."""
import argparse
import json
import math
import os
from pathlib import Path
from statistics import median
import subprocess
import tempfile
import time

from bench import systems, trials
from bench.stats import paired
import capture

ACTIONS = ("fresh", "repeat", "edit", "changed", "mistake", "repair")
OBSERVED = ("modules", "targets", "claims", "statements", "dependencies",
            "rattle", "binaries", "library")


def request(worker, query):
    start = time.perf_counter()
    worker.stdin.write(query)
    worker.stdin.flush()
    phases = {}
    while True:
        packet = json.loads(worker.stdout.readline())
        if "phase" not in packet:
            return packet, dict(seconds=time.perf_counter() - start, phases=phases)
        name = packet["phase"]
        if name in phases:
            raise ValueError("duplicate verification step")
        phases[name] = time.perf_counter() - start


def volume(root, worker, jobs, side):
    source = root / "volume.ml"
    example = Path("editors/vscode/example/volume.ml").read_bytes()
    edit = example.replace(b"display (limit 101)", b"display (limit 37)")
    changed = example.replace(b"level > 100", b"level >= 100")
    bad = example.replace(b"then 100 else level", b"then 99 else level")
    query = json.dumps(dict(file=source.name, provider=None, only="limit", jobs=jobs)) + "\n"
    samples, keys, objects, terms, drivers = {}, {}, {}, {}, set()
    texts = (example, example, edit, changed, bad, changed)
    for action, text in zip(ACTIONS, texts, strict=True):
        source.write_bytes(text)
        result, timing = request(worker, query)
        samples[action] = timing
        if source.read_bytes() != text:
            raise ValueError("changed source during the editor check")
        if action == "mistake":
            failure, = result["diagnostics"]
            if (result["proof"] is not False or failure["code"] != "V110"
                    or failure["inputs"] != [101] or failure["observed"]["value"] != 99):
                raise ValueError("missing counterexample")
            continue
        reused = action in ("repeat", "repair")
        identical = action == "edit" and side == "current"
        replay = "reuse" if identical else "kernels"
        phases = ["inputs", "audit"] if reused else ["inputs", "compile", replay, "audit"]
        if (list(timing["phases"]) != phases or result["reused"] != reused
                or result.get("replaySource") != (keys["fresh"] if identical else None)):
            raise ValueError("unexpected proof work for " + action)
        proof = result["evidence"]
        drivers.add(proof["driver"])
        scope = proof["selections"]["Volume"]
        if (result["proof"] is not True or proof["kernels"] != ["new", "proved"] or proof["axioms"]
                or scope["request"] != "limit" or scope["included"] != ["nonnegative", "correct", "limit"]
                or proof["sources"] != capture.fingerprint({"source/volume.ml": text})
                or "Code.contract_limit" not in proof["claims"]):
            raise ValueError("wrong selection, source snapshot or proof result")
        keys[action] = result["key"]
        objects[action] = proof["native"]["volume.o"]
        terms[action] = capture.identity({k: proof[k] for k in OBSERVED})
    if (len(set(keys.values())) != 3 or keys["repeat"] != keys["fresh"] or keys["repair"] != keys["changed"]
            or objects["fresh"] == objects["edit"] or terms["fresh"] != terms["edit"]
            or terms["changed"] == terms["fresh"]):
        raise ValueError("expected three builds, a changed object and two distinct proofs")
    driver, = drivers
    return samples, driver, capture.identity(dict(terms=terms, objects=objects))


def session(host, command, jobs, side, exercise):
    timer = ["/usr/bin/time", *(["-l"] if host == "Darwin" else ["-f", "peak %M"])]
    with tempfile.TemporaryDirectory(prefix="vox-select-") as tmp, tempfile.TemporaryFile() as log:
        root = Path(tmp).resolve()
        env = dict(os.environ, LC_ALL="C", VOX_OUT=str(root / "out"))
        env.pop("PYTHONPATH", None)
        cpu, start = trials.usage(), time.perf_counter()
        with subprocess.Popen([*timer, command, "editor", "--progress"], cwd=root, env=env,
                              stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, stderr=log) as worker:
            try:
                samples, driver, identity = exercise(root, worker, jobs, side)
            finally:
                worker.stdin.close()
            if worker.wait(timeout=60) or worker.stdout.read():
                raise ValueError("unexpected editor exit")
        duration, used = time.perf_counter() - start, trials.usage() - cpu
        log.seek(0)
        counters = trials.parse_metrics(log.read().decode(), host, True)
    return dict(samples=samples, seconds=duration, cpu=used, **counters), driver, identity


def collect(rounds, jobs, commands, actions, exercise):
    host = systems.machine()
    records, drivers, evidence = [], {}, set()
    for i in range(1, rounds + 1):
        for side in (list(commands) if i % 2 else list(commands)[::-1]):
            row, driver, identity = session(host["system"], commands[side], jobs, side, exercise)
            if drivers.setdefault(side, driver) != driver:
                raise ValueError("driver changed during comparison")
            evidence.add(identity)
            records.append(dict(side=side, round=i, **row))
            print(i, side, *(f"{row['samples'][k]['seconds']:.3f}" for k in actions), flush=True)
    if len(evidence) != 1:
        raise ValueError("different proof inputs or native objects across trials")
    digest, = evidence
    return dict(rounds=rounds, jobs=jobs, host=host, drivers=drivers, evidence=digest, measurements=records)


def table(result, actions):
    rows, n = result["measurements"], result["rounds"]
    compared = "previous" in result["drivers"]
    new, old = ("current", "previous") if compared else ("reviewed", "bare")
    if (type(n) is not int or n < 2 or n % 2 or set(result["drivers"]) != {old, new}
            or len(set(result["drivers"].values())) != 1 + int(compared)):
        raise ValueError("incorrect driver identities or number of rounds")
    expected = [(i, s) for i in range(1, n + 1) for s in ((new, old) if i % 2 else (old, new))]
    if [(r["round"], r["side"]) for r in rows] != expected:
        raise ValueError("missing trial or wrong order")

    def measure(name, read):
        def series(side):
            return [read(r) for r in rows if r["side"] == side]
        a, b = series(old), series(new)
        if name == "G instructions" and all(x is None for x in a + b):
            return
        if not all(type(x) in (int, float) and math.isfinite(x) and x > 0 for x in a + b):
            raise ValueError("bad measurement for " + name)
        summary = paired(a, b)
        print(f"| {name} | {min(a):.3f} / {median(a):.3f} | {min(b):.3f} / {median(b):.3f} | "
              f"{summary['ratio']:.3f} |")

    print(f"| Action | {old} | {new} | Ratio |")
    print("| --- | ---: | ---: | ---: |")
    for key in actions:
        measure(key + " s", lambda r: r["samples"][key]["seconds"])
    measure("session s", lambda r: r["seconds"])
    measure("CPU s", lambda r: r["cpu"])
    measure("Peak MiB", lambda r: r["peakBytes"] / 2**20)
    measure("G instructions", lambda r: r["instructions"] / 1e9 if r["instructions"] is not None else None)


def run(actions, exercise, *, compare=False):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--show", action="store_true", help="summarize a saved run")
    if compare:
        parser.add_argument("--reference", type=Path, help="checkout of the previous editor")
    parser.add_argument("--jobs", type=int, default=2)
    parser.add_argument("--rounds", type=int, default=8)
    args = parser.parse_args()
    if args.show:
        table(json.loads(args.output.read_bytes()), actions)
    else:
        if args.output.exists() or args.rounds < 2 or args.rounds % 2 or args.jobs < 1:
            parser.error("choose a new output, a positive even number of rounds and positive jobs")
        current = Path("aurox/vox").resolve(strict=True)
        if compare:
            if not args.reference:
                parser.error("specify the earlier checkout with --reference")
            commands = dict(current=current, previous=(args.reference / "aurox/vox").resolve(strict=True))
            if commands["previous"] == current:
                parser.error("choose different editor drivers")
        else:
            commands = dict(reviewed=current, bare=current)
        result = collect(args.rounds, args.jobs, commands, actions, exercise)
        table(result, actions)
        with args.output.open("x") as out:
            json.dump(result, out, indent=2, sort_keys=True)
            out.write("\n")


if __name__ == "__main__":
    run(ACTIONS, volume, compare=True)
