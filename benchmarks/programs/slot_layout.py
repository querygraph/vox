"""Check whether a float control that bypasses Parallel.init depends on link order."""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
from unittest.mock import patch

import capture
from bench import trials
import report
import slot_cost as costs
import trees

LINKS = ("probe", "ordered", "compare")
JOBS = (0, 1, 8)
SIDES = costs.SIDES


def series(rounds):
    # Use exactly the permutation of the main trial for three capacities.
    with patch.object(trees, "JOBS", JOBS):
        return list(trees.schedule(LINKS, rounds))


def relink(client, order, name):
    env = os.environ.copy()
    env.pop("OCAMLPARAM", None)
    subprocess.run(["ocamlfind", "ocamlopt", "-O3", "-package", "unix", "-linkpkg",
                    "-I", "../proof", "../proof/aurox.cmx", "../proof/aurox__Parallel.cmx",
                    "clock.o", "timing.cmx", "meter.cmx", "runner.cmx", "slot_probes.cmx",
                    "-ccopt", f"-Wl,-order_file,{order}", "-o", name],
                   cwd=client, env=env, check=True)


def symbols(executable):
    raw = subprocess.check_output(["nm", "-n", executable], text=True)
    return (parts for line in raw.splitlines() if len(parts := line.split()) == 3)


def controls(client, name):
    objects = ["slot_probes.o", "runner.o", "../proof/aurox__Parallel.o"]
    return dict(code=capture.file_digest(client / name),
                objects={obj: capture.file_digest(client / obj) for obj in objects})


def collect(root, before):
    checks, inputs, clients = [], [], {}
    for side, source in zip(SIDES, [before, Path.cwd()], strict=True):
        sources, binaries, record = costs.build(source, root / side)
        checks.append(record)
        inputs.append(sources)
        clients[side] = binaries["float"].parent
    costs.compare(*checks)
    a, b = inputs
    costs.check_sources({k: [a.get(k), b.get(k)] for k in a.keys() | b.keys() if a.get(k) != b.get(k)})
    select = re.compile(r"^_caml(Stdlib|Slot_probes|Runner|_compare|_array|_make_vect|"
                        r"_floatarray|_create_floatarray|_modify|_alloc)")
    common = [s for _, kind, s in symbols(clients["before"] / "probe") if kind == "T" and select.match(s)]
    for name, extra in (("ordered", []), ("compare", ["_compare_val"])):
        order = root / (name + ".order")
        order.write_text("\n".join(common + extra) + "\n")
        for client in clients.values():
            relink(client, order, name)

    rounds, runs = 24, 128
    task = costs.workloads()["float"]
    data = {exe: dict(builds={s: controls(path, exe) for s, path in clients.items()},
                      measurements={str(j): [] for j in JOBS}) for exe in LINKS}
    sequence = 0
    for i, j, exe in series(rounds):
        for side in (SIDES if i % 2 else reversed(SIDES)):
            cmd = trees.command(clients[side] / exe, task, j, runs)
            metrics = trials.measure("Darwin", cmd, task.expected, False)
            row = dict(round=i, side=side, sequence=sequence, metrics=metrics)
            data[exe]["measurements"][str(j)].append(row)
            sequence += 1
    for test in data.values():
        test["summary"] = {j: trials.summarize(rows, SIDES, rounds) for j, rows in test["measurements"].items()}
    return dict(rounds=rounds, runs=runs, executables=data)


def render(record, reference=None):
    data = record["executables"]
    rounds = record["rounds"]
    if set(data) != set(LINKS) or (rounds, record["runs"]) != (24, 128):
        raise ValueError("wrong experiment")
    for side, base in data["probe"]["builds"].items():
        if reference and base["code"] != reference["builds"][side]["probes"]:
            raise ValueError("default executable differs from the main experiment")
        if any(base["objects"] != d["builds"][side]["objects"] for d in data.values()):
            raise ValueError("different objects for a relink")
        if len({d["builds"][side]["code"] for d in data.values()}) != len(LINKS):
            raise ValueError("link orders produced identical executables")
    seq = 0
    for i, j, name in series(rounds):
        rows = data[name]["measurements"][str(j)]
        pair = rows[2 * i - 2:2 * i]
        for row, side in zip(pair, SIDES if i % 2 else reversed(SIDES), strict=True):
            if (row["round"], row["side"], row["sequence"]) != (i, side, seq):
                raise ValueError("changed order")
            seq += 1

    result = []
    for name in LINKS:
        ratios = []
        for j in JOBS:
            rows = data[name]["measurements"][str(j)]
            ss = trials.summarize(rows, SIDES, rounds)
            if len(rows) != 2 * rounds or ss != data[name]["summary"][str(j)]:
                raise ValueError("incorrect summary")
            ratios.append(f'{ss["seconds"]["ratio"]:.3f}')
        result.append((name, *ratios))
    return report.table(("Link order", "Direct", "One domain", "Eight domains"), result)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("data", type=Path)
    parser.add_argument("--before", type=Path, help="repeat the experiment on an Intel Mac")
    args = parser.parse_args()
    if args.before:
        if args.data.exists():
            parser.error("choose a new output")
        with tempfile.TemporaryDirectory() as folder:
            trial = collect(Path(folder).resolve(), args.before.resolve())
        args.data.write_text(json.dumps(trial, sort_keys=True, indent=2) + "\n")
    print(render(json.loads(args.data.read_bytes())))
