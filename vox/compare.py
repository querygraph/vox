"""Interleave cold end-to-end replays. Keep raw samples and both trust reports."""
import argparse
import json
from statistics import median

from capture import OUT, TOOLS, publish
from replay import load, replay


def compare(jobs, rounds):
    if min(jobs, rounds) < 1:
        raise ValueError("positive jobs and rounds required")
    _, build = load()
    mutations = json.loads((OUT / "model.json").read_bytes())["mutations"]
    backends = ["lean", "antt"]
    reports = {}
    for workers in sorted({1, jobs}):
        samples = {b: [] for b in backends}
        for i in range(rounds):
            for backend in backends if i % 2 == 0 else reversed(backends):
                run = replay(backend, workers)
                if run["buildId"] != build:
                    raise ValueError("inconsistent program across checks")
                samples[backend].append(run)
        for backend, runs in samples.items():
            times = [r["seconds"] for r in runs]
            reports[f"{backend}-{workers}"] = {
                "samples": runs, "minimum": min(times), "median": median(times),
                "templateBytes": (TOOLS / f"check.{backend}.in").stat().st_size,
            }
    publish(OUT / "comparison.json", dict(buildId=build, mutations=mutations, reports=reports))
    print("All checks passed for", build, OUT / "comparison.json")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("-j", type=int, required=True)
    parser.add_argument("--rounds", type=int, required=True)
    args = parser.parse_args()
    compare(args.j, args.rounds)
