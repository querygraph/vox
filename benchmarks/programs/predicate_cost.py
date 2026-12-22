"""Measure a reviewed predicate against the same named promise on proof reuse."""
import argparse
import json
from pathlib import Path
import shutil
import tempfile

import capture
from bench import systems, trials
from check_cost import timed

SIDES = ("name", "review")


def measure(host, command, rounds, args, promise, occurrences):
    name = promise.split()[0]
    check = ["check", *args, "--summary", "--expect", promise]
    _, reference = timed(host, command, [*check, "--review", name])
    review, = reference.pop("reviews")
    if (review["occurrences"] != occurrences or review["matched"]
            or review["digest"] != capture.identity(review["contract"])
            or review["contract"]["function"] != name
            or name + " " + review["contract"]["promise"] != promise):
        raise ValueError("different contract on the first check")
    for target in reference["targets"]:
        if target["reused"]:
            raise ValueError("expected a fresh proof")
        target["reused"] = True
    review["matched"] = True
    pin = name + "=" + review["digest"]
    samples = []
    for index in range(rounds + 1):
        for side in SIDES if index % 2 else reversed(SIDES):
            call = check if side == "name" else [*check, "--review", pin]
            metrics, report = timed(host, command, call)
            if side == "review" and report.pop("reviews") != [review]:
                raise ValueError("different review on reuse")
            if report != reference:
                raise ValueError("different check or missing reuse")
            samples.append(dict(side=side, round=index, metrics=metrics))
        print(name, index, flush=True)
    return dict(promise=promise, digest=review["digest"], occurrences=occurrences,
                keys=[item["key"] for item in reference["targets"]],
                measurements=samples, summary=trials.summarize(samples, SIDES, rounds))


def collect(root, rounds):
    machine = systems.machine()
    sources = capture.inputs()
    # The timing harness runs from the launcher's grandparent. Keep both
    # workloads' proof caches under the same empty temporary directory.
    command = root / "bin" / "vox"
    command.parent.mkdir()
    command.symlink_to(Path("aurox/vox").resolve())
    for filename in ("fare.ml", "fare.mli", "gate.ml", "vox.project.json"):
        shutil.copyfile(Path("examples/fares") / filename, root / filename)
    shutil.copyfile("editors/vscode/example/privacy.ml", root / "privacy.ml")
    host = machine["system"]
    fares = measure(host, command, rounds, ["."], "Fare.ticket requires valid ensures correct", 2)
    privacy = measure(host, command, rounds, ["privacy.ml", "--only", "search"],
                      "Privacy.search ensures correct", 1)
    if capture.inputs() != sources:
        raise ValueError("driver inputs changed")
    return dict(host=machine, rounds=rounds, sources=capture.identity(capture.fingerprint(sources)),
                fares=fares, privacy=privacy)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--rounds", type=int, default=12)
    args = parser.parse_args()
    if args.output.exists() or args.rounds < 2 or args.rounds % 2:
        parser.error("choose a new file and a positive even number of rounds")
    with tempfile.TemporaryDirectory(prefix="vox-review-bench-") as folder:
        result = collect(Path(folder).resolve(), args.rounds)
    with args.output.open("x") as out:
        json.dump(result, out, indent=2, sort_keys=True)
        out.write("\n")
