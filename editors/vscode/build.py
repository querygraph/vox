"""Build and test a local VSIX, including the matching Vox command.

manifest.json has what is Vox's own. The shared core adds the rest and
makes package.json. `--manifest` stops after writing it.
"""
import os
from pathlib import Path
import subprocess
import sys
import tempfile

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools"))
from vox_vsix import HERE, OUTPUT, ROOT, package


MANIFEST = "JSON.stringify(require('./core/manifest').manifest(require('./manifest.json')), null, 2)"


def main():
    made = subprocess.run(["node", "-p", MANIFEST], cwd=HERE, check=True, capture_output=True).stdout
    if (HERE / "package.json").read_bytes() != made:
        (HERE / "package.json").write_bytes(made)
    if "--manifest" in sys.argv:
        return
    OUTPUT.mkdir(parents=True, exist_ok=True)
    tests = sorted((HERE / "test").glob("*.test.js"))
    subprocess.run(["node", "--test", *tests], check=True, cwd=HERE)
    with tempfile.TemporaryDirectory(dir=OUTPUT, prefix="package-") as tmp:
        subprocess.run([sys.executable, "-B", "vox/pack.py"], cwd=ROOT,
                       env=dict(os.environ, VOX_OUT=tmp), check=True)
        driver = Path(tmp) / "distribution/aurox/vox"
        print(package(OUTPUT, driver))


if __name__ == "__main__":
    main()
