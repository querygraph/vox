"""Rebuild the vault tables from the four installed-package measurements."""
from collections import defaultdict
import json
from statistics import median

from bench.stats import paired
from results import ROOT
import vault

HOSTS = (("macos", "Darwin", "Mac"), ("linux", "Linux", "Linux VM"))
DENSITIES = {"sparse": "1 in 64", "public": "All"}


def recorded(host, system, sources):
    first = None
    for suffix in ("", "-repeat"):
        path = ROOT / f"{host}-vault{suffix}.json"
        report = json.loads(path.read_bytes())
        vault.verify(report, sources)
        machine = report["machine"]
        if (machine["system"], machine["compiler"], report["jobs"], report["rounds"]) != (
                system, "5.4.0+ox", 8, 6):
            raise ValueError(f"different host, compiler or schedule in {path}")
        identity = machine, report["libraries"], report["binary"]
        if first is not None and identity != first:
            raise ValueError(f"changed toolchain or binary in {path}")
        first = identity
        yield from report["samples"]


def allocation_rows(allocations):
    for part in vault.BATCH:
        for side, jobs in vault.variants(part, 8):
            label = {"plain": "Sequential", "stage": "Separate stage", "vox": f"Vox ({jobs})"}[side]
            counts = []
            for density in DENSITIES:
                # All samples, both machines, including the warm-ups.
                amount, = allocations[density, part, side, jobs]
                counts.append(f"{amount:,}")
            yield f"| {part} | {label} | " + " | ".join(counts) + " |"


def time_rows(host, readings):
    for density, description in DENSITIES.items():
        base = readings[density, "plain", 1]
        for side, jobs in vault.variants("full", 8):
            label = "Sequential" if side == "plain" else f"Vox ({jobs})"
            rows = readings[density, side, jobs]
            # The schedule check gives identical series/round order for both.
            times = paired([r["seconds"] for r in base], [r["seconds"] for r in rows])
            cpu = paired([r["cpu"] for r in base], [r["cpu"] for r in rows])
            ms = 1000 / vault.BATCH["full"]
            peak = median(r["peakBytes"] for r in rows) / 2**20
            yield (f"| {host} | {description} | {label} | {ms*times['b']['min']:.2f} "
                   f"| {ms*times['b']['median']:.2f} | {ms*cpu['b']['median']:.2f} | {peak:.1f} "
                   f"| {times['ratio']:.3f} | {cpu['ratio']:.3f} |")


def tables():
    sources = vault.inputs()
    allocations = defaultdict(set)
    times = []
    for host, system, label in HOSTS:
        readings = defaultdict(list)
        for row in recorded(host, system, sources):
            density, part, side, jobs = (row[k] for k in ("density", "part", "side", "jobs"))
            metrics = row["metrics"]
            allocations[density, part, side, jobs].add(metrics["allocatedBytes"])
            if row["round"] and part == "full":
                readings[density, side, jobs].append(metrics)
        times.extend(time_rows(label, readings))
    return "\n".join(allocation_rows(allocations)), "\n".join(times)


if __name__ == "__main__":
    print(*tables(), sep="\n\n")
