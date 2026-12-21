"""Time project checking, reuse, offline verification and a shared proof edit."""
import argparse
import json
from pathlib import Path
import sys
import tempfile

from bench import systems
import capture
from check_cost import timed

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "examples"))
from workbook.check import AFFECTED, TARGETS, assemble, validate

MODES = ("cold", "repeat", "offline", "edit")
PROOF = ("rattle", "binaries", "library", "claims", "statements", "dependencies")


def sources(root):
    return {f.name: f.read_bytes() for f in root.iterdir() if f.is_file()}


def audit(targets, project):
    """Compare actual link objects and checked claims across all trials."""
    store = Path(project["directory"]).parent.parent
    proofs = {}
    drivers = set()
    for row in targets:
        name, key = row["file"], row["key"]
        entry = project["modules"][name]
        proof = json.loads((store / key / "proof/result.json").read_bytes())
        if (key != entry["key"] or proof["kernels"] != ["new", "proved"] or proof["axioms"]
                or proof["sources"] != entry["sources"] or proof["claims"] != entry["claims"]):
            raise ValueError("unexpected evidence for " + name)
        drivers.add(proof["driver"])
        proofs[name] = {field: proof[field] for field in PROOF}
    driver, = drivers
    identity = capture.identity(dict(native=project["native"], link=project["link"], proofs=proofs))
    return driver, identity


def run(host, exe, root, jobs, side, index):
    assemble(root)
    before = sources(root)
    measurements = []
    args = ["check", root, "--summary", "-j", str(jobs)]
    offline = ["verify", "--project", root]
    wire = root / "wire.antt"
    for mode in MODES:
        if mode == "edit":
            wire.write_bytes(before[wire.name] + b"\n-- Maintenance note.\n")
        metrics, result = timed(host, exe, offline if mode == "offline" else args, timeout=None)
        if mode == "offline":
            driver, identity = audit(baseline, result)
        else:
            changed = {"cold": TARGETS, "edit": AFFECTED, "repeat": []}[mode]
            rows = validate(result, changed)
            if mode == "cold":
                baseline = rows
                keys = {r["file"]: r["key"] for r in rows}
            else:
                if [r["file"] for r in rows if r["key"] != keys[r["file"]]] != changed:
                    raise ValueError("different keys for unchanged modules")
        measurements.append(dict(side=side, round=index, mode=mode, **metrics))
        print(side, index, mode, f"{metrics['seconds']:.3f} s", flush=True)
    # Independently audit the edit outside the timed section.
    _, edited = timed(host, exe, offline, timeout=None)
    if audit(rows, edited) != (driver, identity):
        raise ValueError("a comment changed native code, tools or claims")
    wire.write_bytes(before[wire.name])
    if before != sources(root):
        raise ValueError("changed project sources")
    return measurements, capture.identity(capture.fingerprint(before)), driver, identity


def collect(rounds, jobs, reference):
    host = systems.machine()
    commands = {"current": Path("aurox/vox").resolve()}
    if reference:
        commands["reference"] = (reference / "aurox/vox").resolve(strict=True)
        if len(set(commands.values())) != len(commands):
            raise ValueError("use two different checkouts")
    measurements, drivers = [], {}
    inputs = set()
    for i in range(1, rounds + 1):
        order = list(commands) if i % 2 else list(reversed(commands))
        for side in order:
            with tempfile.TemporaryDirectory(prefix="vox-trial-") as tmp:
                rows, source, driver, identity = run(host["system"], commands[side],
                                                      Path(tmp).resolve() / "book", jobs, side, i)
            measurements.extend(rows)
            inputs.add((source, identity))
            if len(inputs) != 1 or drivers.setdefault(side, driver) != driver:
                raise ValueError("different project, native objects, tools or checked claims")
    if len(set(drivers.values())) != len(commands):
        raise ValueError("expected different drivers in the two checkouts")
    return dict(host=host, jobs=jobs, rounds=rounds, drivers=drivers, sources=source,
                evidence=identity, measurements=measurements)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--rounds", type=int, default=4)
    parser.add_argument("--jobs", type=int, default=8)
    parser.add_argument("--reference", type=Path, help="checkout for paired comparisons")
    args = parser.parse_args()
    if args.output.exists() or args.rounds < 2 or args.rounds % 2 or args.jobs < 1:
        parser.error("choose a new output, a positive even number of rounds and positive jobs")
    data = collect(args.rounds, args.jobs, args.reference)
    with args.output.open("x") as out:
        json.dump(data, out, indent=2, sort_keys=True)
        out.write("\n")
