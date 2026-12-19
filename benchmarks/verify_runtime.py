"""Verify the V5 paired runs against the published V4 controls."""
from pathlib import Path

from bench import trials
from bench.runtime import harness
from capture import digest, fingerprint, identity, inputs
from contracts import CONTRACTS
from histogram import race
from policy import LEAN_CLAIMS
from verify import cells, linux_applications, native, read, replays

DATA = Path(__file__).resolve().parent / "0.2.0"


def check_race(name, report, sha, applications):
    baseline, previous = read("macos-library" if name == "macos" else name)
    pairs, _ = read(name + "-race", DATA)
    for field in ("host", "workers", "runs", "inputs", "harness", "expected", "annotationFlags", "cpp"):
        if baseline[field] != report[field]:
            raise ValueError(f"{name}: changed {field}")
    changes = {k for k in baseline["sources"].keys() | report["sources"].keys()
               if baseline["sources"].get(k) != report["sources"].get(k)}
    if changes != {"aurox/scheduler.mli", "aurox/histogram.ml", "aurox/histogram_test.ml"}:
        raise ValueError(f"{name}: different library changes")
    if (report["harness"] != harness()
            or any(digest(Path(p).read_bytes()) != h for p, h in report["sources"].items())):
        raise ValueError(f"{name}: different source or harness in this checkout")
    driver = race.DRIVER
    replacement = race.pooled({driver: driver.read_bytes()})[driver]
    if (pairs["original"] != previous or pairs["current"] != sha
            or pairs["binary"] != digest(race.binary_bytes())
            or pairs["pooledDriver"] != digest(replacement)):
        raise ValueError(f"{name}: changed report, input or driver")
    workers = report["workers"]
    if (pairs["workers"] != workers or pairs["runs"] != report["runs"] or pairs["rounds"] != 12
            or set(pairs["checks"]) != {f"observed-{j}" for j in workers}):
        raise ValueError(f"{name}: different paired experiment")
    bins = pairs["executables"]
    known = dict(original=baseline["executables"]["observed"], fresh=report["executables"]["observed"])
    known.update({k: report["executables"][k] for k in applications})
    if (bins != dict(known, pool=bins["pool"]) or len(set(bins.values())) != len(bins)
            or any(bins[k] != baseline["executables"][k] for k in applications)):
        raise ValueError(f"{name}: wrong binaries")
    sides = [*race.NATIVE, *((k, "pool") for k in applications)]
    cases = [(s, j, w) for s in sides for j in workers for w in race.CASES]
    cells(name + "-race", pairs, cases, report["runs"])
    for cell in pairs["comparisons"]:
        required = {"seconds", "cpu", "effectiveCpus", "peakBytes", "processCpu", "processSeconds"}
        if cell["a"] not in applications:
            required.add("allocatedBytes")
        if name == "macos":
            required.add("instructions")
        if set(cell["results"]) != required:
            raise ValueError(f"{name}: missing or unexpected metric")


def check(name, workers, applications):
    report, sha = native(name, trials.NATIVE, applications, DATA)
    if (report["workers"], report["rounds"], report["runs"]) != (workers, 6, 16):
        raise ValueError(f"{name}: wrong trial settings")
    for suffix, rounds in [("repeat", 12), ("noise", 24)]:
        retest, _ = read(f"{name}-{suffix}", DATA)
        if (retest["tolerance"], retest["rounds"]) != (0.075, rounds):
            raise ValueError(f"{name}: wrong repeat settings")
    check_race(name, report, sha, applications)
    return report


if __name__ == "__main__":
    mac = check("macos", [1, 8, 36], ["cpp"])
    linux = check("linux", [1, 8], ["cpp", "rattle"])
    if linux["executables"]["plain"] != linux["executables"]["observed"]:
        raise ValueError("Linux native executables differ")
    for field in ("sources", "annotationFlags", "inputs", "expected", "harness"):
        if mac[field] != linux[field]:
            raise ValueError(f"macOS and Linux differ on {field}")
    linux_applications(linux, DATA)
    receipt = replays(DATA, identity(fingerprint(inputs())))
    expected = {key: len(CONTRACTS[key].claims) for key in ("applications", "library")}
    if receipt["claims"] != dict(expected, lean=len(LEAN_CLAIMS)):
        raise ValueError("wrong number of claims in the release")
