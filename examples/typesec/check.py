"""Link the exact generated TypeSec decisions to the installed Aurox library."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent


def check(checkout):
    # Only the pinned blob is compiled. Leave the checkout, its branch
    # and any local policy experiments alone.
    pin = json.loads((HERE / "policy.json").read_bytes())
    blob = pin["revision"] + ":" + pin["path"]
    code = subprocess.check_output(["git", "-C", checkout, "show", blob])
    if hashlib.sha256(code).hexdigest() != pin["sha256"] or code != (HERE / "verified.ml").read_bytes():
        raise ValueError("unexpected TypeSec policy module")
    modules = ["verified.ml", "recall.ml", "ranked.ml", "queries.ml", "test_recall.ml"]
    with tempfile.TemporaryDirectory(prefix="vox-recall-") as folder:
        root = Path(folder)
        (root / "verified.ml").write_bytes(code)
        for name in modules[1:]:
            shutil.copyfile(HERE / name, root / name)
        subprocess.run(["ocamlfind", "ocamlopt", "-O3", "-linkpkg", "-package", "aurox",
                        *modules, "-o", "test_recall"],
                       cwd=root, check=True)
        subprocess.run([root / "test_recall"], cwd=root, check=True, timeout=120)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("checkout", type=Path)
    check(parser.parse_args().checkout)
