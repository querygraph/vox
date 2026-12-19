"""Check the V6 and V7 comparisons, repeat trials and portable replay receipts."""
import re

from capture import fingerprint, identity, inputs
from contracts import CONTRACTS
from policy import LEAN_CLAIMS
from proof_results import render_proofs
import ranges
import retest
from results import ROOT, render
import two_rows
import vault_results
from verify import read, replays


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
    if system == "Darwin":
        two_rows.verify((ROOT / "macos-ranges.json").read_bytes(), read("macos-two-rows", ROOT)[0])
    return base["sources"]


def release():
    # Preserve the measurements as they were published in 56ace6d.
    for host, expected in (
        ("linux", "50ff6849bc724931587e1ab40ad34acde328c3222217f39328bfea5f6801acbf"),
        ("macos", "c60e3e8be9b91a280783931211f807d86698d1bad53932d0813ad0b559110384"),
    ):
        if read(f"v6-{host}-replay", ROOT)[1] != expected:
            raise ValueError(f"{host}: the archived V6 receipt changed")
    for host in ("macos", "linux"):
        data, _ = read(host + "-replay", ROOT)
        one, many = data["full"]
        if one["capacity"] != 1 or one["pool"]["workers"] or one["pool"]["calls"]:
            raise ValueError(f"{host}: the single job dispatched work")
        for result in (one, many, data["standalone"]):
            if result["pool"]["batches"] != 96 or not all(
                    re.fullmatch("[0-9a-f]{64}", result[field]) for field in ("observations", "evidence")):
                raise ValueError(f"{host}: incomplete replay receipt")
    receipt = replays(ROOT, identity(fingerprint(inputs())))
    counts = {k: len(CONTRACTS[k].claims) for k in ("applications", "library")}
    if receipt["claims"] != dict(counts, lean=len(LEAN_CLAIMS)):
        raise ValueError("different proof counts in release and checkout")


if __name__ == "__main__":
    if platform("macos", "Darwin", [1, 8, 36]) != platform("linux", "Linux", [1, 8]):
        raise ValueError("different benchmark sources across platforms")
    if render() != (ROOT.parent / "recall/RESULTS.md").read_text():
        raise ValueError("regenerate the tables with benchmarks/recall/results.py")
    if render_proofs() != (ROOT.parent / "recall/PROOFS.md").read_text():
        raise ValueError("regenerate the tables with benchmarks/recall/proof_results.py")
    vault = (ROOT.parent / "recall/VAULT.md").read_text()
    if any(vault.count(table) != 1 for table in vault_results.tables()):
        raise ValueError("regenerate the tables with benchmarks/recall/vault_results.py")
    print("Vault tables match all four recordings")
    release()
