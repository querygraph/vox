"""Compare proof generation before and after reusing scalar safety theorems."""
import argparse
import json
from pathlib import Path
import tempfile

import capture
from bench import systems
from bench.stats import paired
from check_cost import FIELDS, timed
from projects import PRIOR

CHOICES = ("expand", "reuse")
PROVER = (Path("vox/machine_goal.py"), Path("vox/machine_proof.py"))


def prepare(root, sources):
    capture.write_snapshot(root, sources)
    tool = root / "aurox/vox"
    tool.chmod(0o755)
    return tool


def check(folder, receipt):
    record = json.loads((folder / "result.json").read_bytes())
    if (receipt != record or record["claims"] != PRIOR.claims
            or record["kernels"] != ["new", "proved"] or record["axioms"]):
        raise ValueError("incomplete signal proof")
    code = (folder / "Code.antt").read_bytes()
    if capture.digest(code) != record["modules"]["Code.antt"]:
        raise ValueError("proof bytes disagree")
    prefix, sep, _ = code.partition(b"pub safe_clip :")
    if not prefix or not sep:
        raise ValueError("cannot separate the program from the theorem bodies")
    same = {k: record[k] for k in ("sources", "claims", "statements", "model", "kernels",
                                   "assertions", "target", "library", "binaries", "parallel")}
    same["program"] = capture.digest(prefix)
    same["support"] = {k: v for k, v in record["modules"].items() if k != "Code.antt"}
    same["native"] = {k: v for k, v in record["native"].items() if k.endswith((".cmi", ".cmx", ".o"))}
    if "signal.o" not in same["native"]:
        raise ValueError("missing signal object")
    return capture.identity(same), dict(bytes=len(code), code=capture.digest(code), driver=record["driver"])


def collect(root, before, rounds):
    # Both runs use the new reader and the same program. Change only
    # the two modules that implement application of a proved bound.
    current = capture.inputs()
    previous = dict(current)
    for f in PROVER:
        previous[f] = (before / f).read_bytes()
        if previous[f] == current[f]:
            raise ValueError(f"expected the earlier {f} from {before}")
    tools = {k: prepare(root / k, code) for k, code in zip(CHOICES, (previous, current))}
    host = systems.machine()
    records, measurements = {}, []
    identities = set()
    for i in range(rounds):
        for side in (CHOICES if i % 2 == 0 else reversed(CHOICES)):
            output = root / f"{side}-{i}"
            call = ["prove", *PRIOR.arguments(), "--out", output, "-j", "4"]
            metrics, receipt = timed(host["system"], tools[side], call)
            identity, entry = check(output, receipt)
            identities.add(identity)
            if len(identities) != 1 or records.setdefault(side, entry) != entry:
                raise ValueError("different statements, inputs or native products across trials")
            measurements.append(dict(side=side, round=i + 1, metrics=metrics))
            print(i + 1, side, entry["bytes"], f"{metrics['seconds']:.3f}s", flush=True)
    if current != capture.inputs() or any(previous[f] != (before / f).read_bytes() for f in PROVER):
        raise ValueError("sources changed while timing")
    summary = {}
    for key in FIELDS:
        a, b = [[m["metrics"][key] for m in measurements if m["side"] == side] for side in CHOICES]
        summary[key] = paired(a, b) if None not in a + b else None
    return dict(host=host, rounds=rounds, identity=identities.pop(), programs=records,
                measurements=measurements, summary=summary)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--before", required=True, type=Path)
    parser.add_argument("--rounds", type=int, default=6)
    args = parser.parse_args()
    if args.output.exists() or args.rounds < 2 or args.rounds % 2:
        parser.error("choose a new output and an even number of rounds")
    with tempfile.TemporaryDirectory(prefix="paired-safety-") as directory:
        result = collect(Path(directory).resolve(), args.before, args.rounds)
    print(result["summary"])
    with args.output.open("x") as out:
        json.dump(result, out, indent=2, sort_keys=True)
        out.write("\n")
