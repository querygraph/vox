"""Compare the two release replays with this checkout and optional downloads."""
import argparse
from pathlib import Path
import re

from capture import digest, fingerprint, identity, inputs
from contracts import CONTRACTS
from policy import LEAN_CLAIMS
from verify import read, replays
from vox_release import VERSION, assets, check_downloads
from vox_vsix import IMAGE, PINS, SOURCES

ROOT = Path(__file__).resolve().parent / VERSION


def verify(downloads, root=ROOT):
    if root.name != VERSION:
        raise ValueError("run this check in the matching tagged checkout")
    receipt = replays(root, identity(fingerprint(inputs())))
    counts = {k: len(CONTRACTS[k].claims) for k in ("applications", "library")}
    if receipt["claims"] != dict(counts, lean=len(LEAN_CLAIMS)):
        raise ValueError("different proof counts in release and checkout")
    for system in ("macos", "linux"):
        record, _ = read(system + "-replay", root)
        single = record["full"][0]
        if single["capacity"] != 1 or single["pool"]["workers"] or single["pool"]["calls"]:
            raise ValueError("unexpected worker in the single-job run")
        for run in [*record["full"], record["standalone"]]:
            capacity = run["capacity"]
            if type(capacity) is not int or not 1 <= capacity <= run["jobs"]:
                raise ValueError("wrong capacity for this job budget")
            writers = min(8, capacity)
            expected = (f"{writers} snapshot writers, {1024 * writers} committed updates. "
                        "Retained views stayed stable.")
            if run["snapshot"] != expected:
                raise ValueError("wrong Snapshot observation for this capacity")
            if (run["pool"]["batches"] != 96 or not all(
                    re.fullmatch("[0-9a-f]{64}", run[field]) for field in ("observations", "evidence"))):
                raise ValueError("incomplete worker or replay evidence")
    print("Verified claim counts", receipt["claims"])
    expected = [dict(archive=name, sha256=PINS[name]["sha256"]) for name in (IMAGE, SOURCES)]
    if receipt["checker"] != expected:
        raise ValueError("different Docker image or corresponding sources")
    if downloads:
        check_downloads(downloads, receipt)
        raw = (downloads / "receipt.json").read_bytes()
        if raw != (root / "macos-replay.json").read_bytes():
            raise ValueError("the published receipt must match the macOS replay")
        sums = "".join(f"{s['sha256']}  {s['archive']}\n" for s in assets(receipt))
        sums += digest(raw) + "  receipt.json\n"
        if (downloads / "SHA256SUMS").read_bytes() != sums.encode():
            raise ValueError("unexpected checksum list")
        print("Checked the package, proofs, VSIX, image, sources, receipt and SHA256SUMS")


def main(root=ROOT):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("downloads", type=Path, nargs="?")
    verify(parser.parse_args().downloads, root)


if __name__ == "__main__":
    main()
