"""Pair two native releases, isolate reuse, then time the full application."""
import argparse
from collections import Counter
import json
import os
from pathlib import Path
import random
import tempfile

from bench import systems, trials
from bench.runtime import PAIR, artifacts
from capture import digest, publish
from units import replace_once
from vox_repeat import checked_report

CASES = (*trials.HISTOGRAMS, "binary")
NATIVE = (("original", "fresh"), ("fresh", "pool"), ("original", "pool"))
DRIVER = systems.HERE / "native.ml"


def pooled(snapshot):
    # The public driver at both releases must remain byte-identical.
    # Change just the lifetime of the workers in a third private build.
    body = replace_once(DRIVER, snapshot[DRIVER].decode(),
                        "let count ~jobs input = H.Fresh.count ~jobs ~grain:block input\n", "")
    body = replace_once(DRIVER, body, """let histogram ~jobs input runs =
  for _ = 1 to runs do
    Iarray.iter (Printf.printf "%d\\n") (count ~jobs input)
  done""", """let histogram ~jobs input runs =
  P.with_pool (fun pool ->
    let count = H.count_with_pool ~pool ~jobs ~grain:block in
    for _ = 1 to runs do
      Iarray.iter (Printf.printf "%d\\n") (count input)
    done)""")
    return {**snapshot, DRIVER: body.encode()}


def binary_bytes():
    rng = random.Random(94202)
    return bytes(rng.randrange(2) for _ in range(65536)) * 256


def experiment(old_dir, new_dir, rounds):
    old_sha, old, left, _ = checked_report(old_dir)
    new_sha, new, right, files = checked_report(new_dir)
    for key in ("host", "workers", "runs", "inputs", "expected", "harness", "annotationFlags"):
        if old[key] != new[key]:
            raise ValueError(f"different {key} in runtime reports")
    reference = Path(__file__).resolve().parents[1] / "0.1.0/macos-library.json"
    if old["sources"] != json.loads(reference.read_bytes())["sources"]:
        raise ValueError("old driver must use the original library")
    jobs = new["requestedJobs"]
    os.environ.update(VOX_RUNTIME_BENCH="1", VOX_JOBS=str(jobs))
    root = Path(tempfile.mkdtemp(prefix="race-", dir=new_dir))
    print("Paired histograms", root, flush=True)
    snapshot = systems.source_files()
    modified = pooled(snapshot)
    if any(digest(snapshot[Path(p)]) != h for p, h in new["sources"].items()):
        raise ValueError("new application sources changed")
    # Build under the same absolute path as the other two variants.
    # Moving this third tree afterward keeps each set of objects available.
    dest = new_dir / (root.name + "-pool")
    tree = systems.build(dest, modified, jobs, True)
    trees = dict(plain=new_dir / "observed/_build/default", observed=tree)
    if systems.components(trees) != new["objects"]:
        raise ValueError("worker reuse altered the library objects")
    binaries = dict(original=left["observed"], fresh=right["observed"],
                    pool=[tree / systems.PROGRAM], cpp=[new_dir / "cpp"])
    if "rattle" in new["executables"]:
        binaries["rattle"] = [Path(os.environ["VOX_RATTLE_HISTOGRAM"]).resolve(strict=True)]
    hashes = artifacts(binaries)
    external = [k for k in ("cpp", "rattle") if k in binaries]
    if any(hashes[k] != new["executables"][k] for k in external):
        raise ValueError("external executable changed")
    expected = dict(new["expected"])
    checks = trials.validate({"observed": binaries["pool"]}, files, new["workers"], expected)
    binary = binary_bytes()
    files["binary"] = root / "binary"
    files["binary"].write_bytes(binary)
    counts = Counter(binary)
    expected["binary"] = [counts[i] for i in range(256)]
    comparisons = []
    system = new["host"]["system"]
    for a, b in [*NATIVE, *((k, "pool") for k in external)]:
        names = (a, "observed") if a in external else PAIR
        commands = dict(zip(names, (binaries[a], binaries[b])))
        for jobs in new["workers"]:
            for case in CASES:
                # Reuse the native histogram command, time and allocation
                # protocol unchanged for the additional two-symbol input.
                label = "balanced" if case == "binary" else case
                cell = trials.experiment(system, commands, {label: files[case]}, names, jobs,
                                         label, new["runs"], rounds, {label: expected[case]})
                sides = dict(zip(names, (a, b)))
                for row in cell["samples"]:
                    row["side"] = sides[row["side"]]
                cell.update(a=a, b=b, workload=case)
                publish(root / f"{a}-{b}-{jobs}-{case}.json", cell)
                comparisons.append(cell)
    if (artifacts(binaries) != hashes or systems.components(trees) != new["objects"]
            or files["binary"].read_bytes() != binary
            or old_sha != checked_report(old_dir)[0] or new_sha != checked_report(new_dir)[0]):
        raise ValueError("inputs changed during comparison")
    report = dict(original=old_sha, current=new_sha, executables=hashes, checks=checks,
                  binary=digest(binary), pooledDriver=digest(modified[DRIVER]),
                  rounds=rounds, runs=new["runs"], workers=new["workers"],
                  comparisons=comparisons)
    publish(root / "report.json", report)
    publish(new_dir / "race.json", report)
    print("Verified paired report", new_dir / "race.json")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("old", type=Path)
    parser.add_argument("new", type=Path)
    parser.add_argument("--rounds", type=int, default=12)
    args = parser.parse_args()
    if args.rounds < 1:
        parser.error("rounds must be positive")
    experiment(args.old.resolve(), args.new.resolve(), args.rounds)
