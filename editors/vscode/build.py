"""Build and test a local VSIX, including the matching Vox command."""
import os
from pathlib import Path
import subprocess
import sys
import tempfile

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools"))
from vox_vsix import HERE, OUTPUT, ROOT, package


def main():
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
