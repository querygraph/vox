"""Check the V6 comparisons, repeated trials and portable replay receipts."""
from pathlib import Path

from capture import fingerprint, identity, inputs
from contracts import CONTRACTS
from policy import LEAN_CLAIMS
import ranges
import retest
from verify import read, replays

ROOT = Path(__file__).resolve().parents[1] / "0.3.0"


def platform(name, system, workers):
    def recording(tag):
        filename = name + "-" + tag
        data, _ = read(filename, ROOT)
        if data["workers"] != workers or data["host"]["system"] != system:
            raise ValueError(f"unexpected machine in {filename}")
        for result in data["comparisons"]:
            if ("instructions" in result["results"]) != (system == "Darwin"):
                raise ValueError(f"unexpected instruction counters in {filename}")
        return data

    base = recording("ranges")
    policy = recording("policy")
    if policy["host"] != base["host"] or policy["budget"] != base["budget"]:
        raise ValueError("different machines for the two comparisons")
    for original in (base, policy):
        if (original["rounds"], original["runs"]) != (12, 16):
            raise ValueError("different number of rounds or queries")
    control, candidate = (base["sources"][side] for side in ranges.SIDES)
    changed = {k for k in control.keys() | candidate.keys() if control.get(k) != candidate.get(k)}
    if changed != {"aurox/ordered.ml", "aurox/ordered_test.ml", "aurox/parallel.mli",
                   "aurox/vox.json", "aurox/dune-project"}:
        raise ValueError("unexpected differences from the tagged reference")
    if not policy["sources"].items() <= candidate.items():
        raise ValueError("policy and range benchmarks use different inputs")
    for mode, source, tag in [("thin", "ranges", "thin"), ("noise", "ranges", "noise"),
                              ("policy", "policy", "policy-repeat")]:
        previous = (ROOT / f"{name}-{source}.json").read_bytes()
        retest.verify(mode, previous, recording(tag))
    return base["sources"]


if __name__ == "__main__":
    if platform("macos", "Darwin", [1, 8, 36]) != platform("linux", "Linux", [1, 8]):
        raise ValueError("different benchmark sources across platforms")
    receipt = replays(ROOT, identity(fingerprint(inputs())))
    counts = {k: len(CONTRACTS[k].claims) for k in ("applications", "library")}
    if receipt["claims"] != dict(counts, lean=len(LEAN_CLAIMS)):
        raise ValueError("different proof counts in release and checkout")
