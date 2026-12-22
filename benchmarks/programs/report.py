"""Recompute paired tables and check sample order, object identities and summaries."""
import argparse
import json
import math
from pathlib import Path

from bench import trials
from build_cost import OPERATIONS
from projects import BUILDS, WORKLOADS
from trees import JOBS, compatible

SYSTEMS = {"mac": ("Darwin", "Mac"), "linux": ("Linux", "Linux VM")}
COMMANDS = {"prove": "prove", "cold": "first build", "serial": "repeat, 1 worker",
            "warm": "repeat, 4 workers", "verify": "verify"}


def check_rounds(data, sides, pairs):
    count, rows = data["rounds"], data["measurements"]
    if count < 2 or len(rows) != count * len(sides):
        raise ValueError("incomplete measurements")
    for i in range(count):
        shift = i // 2 % len(sides)
        order = sides[shift:] + sides[:shift]
        block = rows[i * len(sides):(i + 1) * len(sides)]
        expected = order[::-1] if i % 2 else order
        if [(r["round"], r["side"]) for r in block] != [(i + 1, side) for side in expected]:
            raise ValueError(f"unexpected order in round {i + 1}")
        for r in block:
            for key in ("seconds", "cpu", "peakBytes", "instructions"):
                cost = r["metrics"][key]
                if cost is None and key == "instructions":
                    continue
                if cost <= 0 or not math.isfinite(cost):
                    raise ValueError(f"invalid {key} in round {i + 1}")
    summary = {key: trials.summarize(rows, pair, count) for key, pair in pairs.items()}
    if summary != data["summary"]:
        raise ValueError("the saved summary differs from the paired observations")
    return rows


def timing(stats, factor=1):
    times = stats["seconds"]["b"]
    return f"{factor * times['min']:.3f} / {factor * times['median']:.3f}"


def ratio(stats, key):
    return f"{stats[key]['ratio']:.2f}" if key in stats else "—"


def builds(data):
    pairs = {"prove-" + side: ("prove", side) for side in ("cold", "warm", "verify")}
    pairs["serial-warm"] = ("serial", "warm")
    rows = check_rounds(data, OPERATIONS, pairs)
    for side, label in COMMANDS.items():
        summary = trials.summarize(rows, ("prove", side), data["rounds"])
        yield (label, timing(summary),
               *(ratio(summary, k) for k in ("seconds", "cpu", "peakBytes", "instructions")))


def executions(data):
    rows = check_rounds(data, JOBS, {str(j): (0, j) for j in JOBS if j})
    if data["runs"] < 1:
        raise ValueError("expected a positive batch count")
    for jobs in JOBS:
        summary = trials.summarize(rows, (0, jobs), data["rounds"])
        allocation = data["allocation"].get(str(jobs))
        if type(allocation) is not int or allocation < 0:
            raise ValueError("missing allocation sample")
        yield (jobs or "direct", timing(summary, 1000 / data["runs"]),
               f"{1 / summary['seconds']['ratio']:.2f}×", ratio(summary, "cpu"),
               f"{summary['peakBytes']['b']['median'] / 2**20:.1f}",
               f"{allocation / 2**20:.3f}", ratio(summary, "instructions"))


def read(root, host, name):
    path = root / f"{name}-{host}.json"
    data = json.loads(path.read_bytes())
    if data["host"]["system"] != SYSTEMS[host][0]:
        raise ValueError(f"unexpected host in {path}")
    return data


def check_pair(data, name, pairs):
    """Independently reconstruct which member should have run first at each capacity."""
    info = data.get("pair")
    if info is None:
        return
    first, second = info["workloads"]
    if not compatible(first, second) or name not in (first, second):
        raise ValueError("invalid comparison workloads")
    who = int(name == second)
    for i, row in enumerate(data["measurements"]):
        if row["sequence"] != 2 * i + (who ^ (i // len(JOBS) % 2)):
            raise ValueError(f"unexpected position in paired run of {name}")
    trial = info, data["runs"], data["rounds"], data["build"]["executable"], data["host"]
    if pairs.setdefault((first, second), trial) != trial:
        raise ValueError("mixed paired experiments")


def tables(root, programs, workloads, systems):
    drivers = set()
    build, native = [], []
    for host in systems:
        _, label = SYSTEMS[host]
        for name in programs:
            data = read(root, host, "build-" + name)
            if data["program"] != name:
                raise ValueError(f"unexpected build for {name}")
            drivers.add(data["sources"])
            build.extend((label, name, *row) for row in builds(data))
        compiled, pairs = {}, {}
        for name in workloads:
            data, program = read(root, host, name), WORKLOADS[name]
            check_pair(data, name, pairs)
            proof = data["build"]
            if (proof["workload"] != name or data["expected"] != program.expected
                    or tuple(data["arguments"]) != program.arguments_at_run
                    or set(proof["statements"]) != set(program.claims)):
                raise ValueError(f"unexpected workload or claims for {name}")
            drivers.add(proof["driver"])
            # Two workloads over the same source can use different command
            # arguments. Require the same proof, object and runtime identities.
            key = json.dumps(proof["sources"], sort_keys=True)
            parts = {k: v for k, v in proof.items() if k not in ("executable", "workload", "harness")}
            if compiled.setdefault(key, parts) != parts:
                raise ValueError(f"changed proof or objects for {name}")
            native.extend((label, name, *row) for row in executions(data))
    if len(drivers) != 1:
        raise ValueError("expected measurements from the same Vox sources")
    return build, native


def table(headers, rows):
    width = len(headers)

    def line(values):
        if len(values) != width:
            raise ValueError("wrong number of columns")
        return "| " + " | ".join(map(str, values)) + " |"

    return "\n".join(map(line, [headers, ["---"] * 3 + ["---:"] * (width - 3), *rows]))


def render(root, programs, workloads, systems):
    build, native = tables(root, programs, workloads, systems)
    return (
        table(("System", "Source", "Command", "s min / median", "Wall", "CPU", "Peak RSS", "Instructions"),
              build),
        table(("System", "Workload", "Domains", "ms min / median", "Speed", "CPU", "Peak MiB",
               "Allocated MiB", "Instructions"), native),
    )


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--data", type=Path, default=Path(__file__).with_name("data"))
    parser.add_argument("--build", nargs="+", choices=BUILDS, required=True)
    parser.add_argument("--run", nargs="+", choices=WORKLOADS, required=True)
    parser.add_argument("--host", nargs="+", choices=SYSTEMS, default=list(SYSTEMS))
    args = parser.parse_args()
    print(*render(args.data, args.build, args.run, args.host), sep="\n\n")
