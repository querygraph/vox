"""Recompute the V5 histogram statistics from the published raw samples."""
import json
from pathlib import Path

from bench.trials import HISTOGRAMS
from measure import summarize

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "0.2.0"


def verify_phases():
    control = json.loads((ROOT / "0.1.0/macos-library.json").read_bytes())
    previous = None
    for name, jobs, runs, rounds in [("phases", [1, 8, 36], 16, 8),
                                     ("phases-one", [1], 8, 16)]:
        record = json.loads((DATA / f"{name}.json").read_bytes())
        if ((record["workers"], record["runs"], record["rounds"]) != (jobs, runs, rounds)
                or record["inputs"] != {k: control["inputs"][k]["sha256"] for k in HISTOGRAMS}
                or any(record["sources"][k] != h for k, h in control["sources"].items()
                       if k.startswith("aurox/"))):
            raise ValueError(f"{name}: unexpected baseline or configuration")
        if previous and any(record[k] != previous[k] for k in ("sources", "host")):
            raise ValueError(f"{name}: incompatible repeat")
        cells = record["comparisons"]
        if [(c["workload"], c["jobs"]) for c in cells] != [
                (case, j) for case in HISTOGRAMS for j in jobs]:
            raise ValueError(f"{name}: incomplete comparisons")
        for c in cells:
            result = summarize(c["samples"], c["jobs"], runs, rounds)
            if c["results"] != result:
                raise ValueError(f"{name}: wrong summary")
        print(f"{name}: {sum(len(c['samples']) for c in cells)} valid samples")
        previous = record


if __name__ == "__main__":
    verify_phases()
