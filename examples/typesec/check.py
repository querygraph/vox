"""Link the exact generated TypeSec decisions to the installed Aurox library."""
import argparse
import hashlib
from pathlib import Path
import shutil
import subprocess
import tempfile

REVISION = "6ba64579cceea250aad82f185971285736a59887"
SOURCE = "oxcaml/memory/verified.ml"
SHA256 = "54c92dc4c1c87b0b4303cacdd42ead22357c6d52feae528c21142e3cc3b5b5bc"


def check(checkout):
    # Only the pinned blob is compiled. Leave the checkout, its branch
    # and any local policy experiments alone.
    code = subprocess.check_output(["git", "-C", checkout, "show", f"{REVISION}:{SOURCE}"])
    if hashlib.sha256(code).hexdigest() != SHA256:
        raise ValueError("unexpected TypeSec policy module")
    with tempfile.TemporaryDirectory(prefix="vox-recall-") as folder:
        root = Path(folder)
        (root / "verified.ml").write_bytes(code)
        for name in ("recall.ml", "test_recall.ml"):
            shutil.copyfile(Path(__file__).with_name(name), root / name)
        subprocess.run(["ocamlfind", "ocamlopt", "-O3", "-linkpkg", "-package", "aurox",
                        "verified.ml", "recall.ml", "test_recall.ml", "-o", "test_recall"],
                       cwd=root, check=True)
        subprocess.run([root / "test_recall"], cwd=root, check=True, timeout=120)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("checkout", type=Path)
    check(parser.parse_args().checkout)
