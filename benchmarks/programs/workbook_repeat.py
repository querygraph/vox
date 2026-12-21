"""Repeat just the offline step of a paired workbook trial on two fixed stores."""
import argparse
import json
from pathlib import Path
import tempfile

from bench import systems
import capture
from check_cost import timed
from workbook_cost import TARGETS, assemble, audit, sources, validate


def collect(baseline, reference, rounds):
    host = systems.machine()
    if host["system"] != baseline["host"]["system"]:
        raise ValueError("need a baseline from this operating system")
    commands = dict(current=Path("aurox/vox").resolve(),
                    reference=(reference / "aurox/vox").resolve(strict=True))
    jobs = baseline["jobs"]
    groups = {}
    samples = []
    with tempfile.TemporaryDirectory(prefix="vox-verify-") as tmp:
        for index, (name, exe) in enumerate(commands.items()):
            root = Path(tmp).resolve() / str(index)
            assemble(root)
            if capture.identity(capture.fingerprint(sources(root))) != baseline["sources"]:
                raise ValueError("workbook sources changed")
            for fresh in (True, False):
                _, result = timed(host["system"], exe,
                                  ["check", root, "--summary", "-j", str(jobs)], timeout=None)
                targets = validate(result, TARGETS if fresh else [])
            groups[name] = (exe, root, targets)
            print("Prepared", name, flush=True)

        names = list(groups)
        for i in range(1, rounds + 1):
            for name in names if i % 2 else names[::-1]:
                exe, root, targets = groups[name]
                metrics, result = timed(host["system"], exe, ["verify", "--project", root])
                if audit(targets, result) != (baseline["drivers"][name], baseline["evidence"]):
                    raise ValueError("the driver, native objects or checked statements changed")
                samples.append(dict(round=i, side=name, **metrics))
                print(i, name, round(metrics["seconds"], 3),
                      round(metrics["peakBytes"] / 2**20, 1), flush=True)
    return dict(host=host, rounds=rounds, jobs=jobs, measurements=samples,
                sources=baseline["sources"], evidence=baseline["evidence"], drivers=baseline["drivers"])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--baseline", type=Path, required=True, help="paired preparation measurements")
    parser.add_argument("--reference", type=Path, required=True, help="original workbook checkout")
    parser.add_argument("--rounds", type=int, default=12)
    args = parser.parse_args()
    if args.rounds < 2 or args.rounds % 2 or args.output.exists():
        parser.error("choose a fresh output file and a positive even number of rounds")
    data = collect(json.loads(args.baseline.read_bytes()), args.reference, args.rounds)
    with args.output.open("x") as out:
        json.dump(data, out, indent=2, sort_keys=True)
        out.write("\n")
