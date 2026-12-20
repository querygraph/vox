"""Compare clean and incremental verification of one multi-module project."""
import argparse
import json
from pathlib import Path
import tempfile

import capture
from bench import systems, trials
from check_cost import timed

HERE = Path("examples/station")
COLD = ("1", "2", "4", "8")
SIDES = (*COLD, "repeat", "client", "provider", "verify")
UNITS = ["fan.ml", "lamp.ml", "sensor.ml"]
EDITS = {"client": "lamp.ml", "provider": "wire.antt"}
REBUILT = {"client": ["lamp.ml"], "provider": ["fan.ml", "lamp.ml"], "repeat": []}


def sources():
    return {p.name: p.read_bytes() for p in HERE.iterdir()
            if p.suffix in (".ml", ".mli", ".antt") or p.name == "vox.project.json"}


def audit(report, side, source):
    """Same statements, native objects and tool inputs on every path."""
    directory = Path(report["directory"])
    store = directory.parent.parent
    if side != "verify":
        expected = REBUILT.get(side, UNITS)
        if report["built"] != expected or report["reused"] != [k for k in UNITS if k not in expected]:
            raise ValueError(f"unexpected invalidation for {side}")
    if report["format"] != "vox-project-1" or set(report["modules"]) != set(UNITS):
        raise ValueError("unexpected project")
    records = {}
    for unit, entry in report["modules"].items():
        selected = {unit} if unit == "sensor.ml" else {unit, "wire.ml", "wire.mli", "wire.antt"}
        expected = capture.fingerprint({"source/" + name: source[name] for name in selected})
        if expected != entry["sources"]:
            raise ValueError(f"unexpected source for {unit}")
        folder = store / entry["key"] / "proof"
        proof = json.loads((folder / "result.json").read_bytes())
        if (proof["kernels"] != ["new", "proved"] or proof["axioms"] or proof["sources"] != expected
                or proof["claims"] != entry["claims"] or len(proof["claims"]) != (15 if unit == "sensor.ml" else 2)):
            raise ValueError(f"unexpected proof for {unit}")
        records[unit] = {name: proof[name] for name in (
            "driver", "rattle", "library", "binaries", "claims", "statements", "dependencies")}
    return capture.identity(dict(link=report["link"], native=report["native"], proofs=records))


def collect(root, rounds):
    machine = systems.machine()
    host = machine["system"]
    command = Path("aurox/vox").resolve()
    driver = capture.inputs()
    original = sources()
    folder = root / "station"
    folder.mkdir()
    for name, data in original.items():
        (folder / name).write_bytes(data)
    active = root / "active"
    _, seed = timed(host, command, ["build", folder, "--out", active, "-j", "8"])
    reference = audit(seed, "8", original)
    observations = []

    for i in range(rounds):
        # Rotate the order of successive pairs and reverse within a pair.
        shift = i // 2 % len(SIDES)
        order = SIDES[shift:] + SIDES[:shift]
        for side in (reversed(order) if i % 2 else order):
            current = original.copy()
            args = ["build", folder, "-j", "8", "--out", active]
            if side in COLD:
                args = ["build", folder, "-j", side, "--out", root / f"clean-{i}-{side}"]
            elif side == "verify":
                args = ["verify", "--project", folder, seed["directory"]]
            elif side in EDITS:
                # Exercise true cache misses on unique source bytes. Keep
                # the intended behavior and the generated statements fixed.
                file = EDITS[side]
                note = f"(* lamp {i} *)" if side == "client" else f"-- wiring {i}"
                current[file] += (note + "\n").encode()
                (folder / file).write_bytes(current[file])
            metrics, result = timed(host, command, args)
            if audit(result, side, current) != reference:
                raise ValueError("different native objects, statements or tools")
            if side in EDITS:
                (folder / file).write_bytes(original[file])
            observations.append(dict(side=side, round=i + 1, metrics=metrics,
                                     key=Path(result["directory"]).name, built=result.get("built", [])))
            print(i + 1, side, f"{metrics['seconds']:.3f}s", flush=True)

    if capture.inputs() != driver or original != sources():
        raise ValueError("driver or client inputs changed")
    comparison = {side: trials.summarize(observations, ("8", side), rounds)
                  for side in SIDES if side != "8"}
    return dict(host=machine, rounds=rounds, client=capture.fingerprint(original),
                sources=capture.identity(capture.fingerprint(driver)), evidence=reference,
                measurements=observations, summary=comparison)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--rounds", type=int, default=8)
    args = parser.parse_args()
    if args.output.exists() or args.rounds < 2 or args.rounds % 2:
        parser.error("choose a new output and a positive even number of rounds")
    with tempfile.TemporaryDirectory(prefix="vox-station-") as tmp:
        data = collect(Path(tmp).resolve(), args.rounds)
    with args.output.open("x") as out:
        json.dump(data, out, indent=2, sort_keys=True)
        out.write("\n")
