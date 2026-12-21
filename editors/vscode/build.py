"""Build a local VSIX from exactly this checkout, including the matching driver."""
from pathlib import Path
import json
import os
import shutil
import subprocess
import sys
import tempfile
from zipfile import ZipFile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
OUTPUT = ROOT / "_build/vscode"


def main():
    OUTPUT.mkdir(parents=True, exist_ok=True)
    manifest = json.loads((HERE / "package.json").read_text())
    result = OUTPUT / f"vox-{manifest['version']}.vsix"
    tests = sorted((HERE / "test").glob("*.test.js"))
    subprocess.run(["node", "--test", *tests], check=True, cwd=HERE)
    with tempfile.TemporaryDirectory(dir=OUTPUT, prefix="package-") as tmp:
        work = Path(tmp)
        build = work / "build"
        subprocess.run([sys.executable, "-B", "vox/pack.py"], cwd=ROOT,
                       env=dict(os.environ, VOX_OUT=str(build)), check=True)
        stage = work / "extension"
        (stage / "bin").mkdir(parents=True)
        for name in ("package.json", "README.md"):
            shutil.copy2(HERE / name, stage)
        for file in HERE.glob("*.js"):
            shutil.copy2(file, stage)
        shutil.copy2(ROOT / "LICENSE", stage / "LICENSE.txt")
        shutil.copytree(HERE / "example", stage / "example")
        driver = build / "distribution/aurox/vox"
        shutil.copy2(driver, stage / "bin/vox")
        tool = [os.environ["VSCE"]] if "VSCE" in os.environ else [
            "npx", "--yes", "--package=@vscode/vsce@4.1.1", "--", "vsce"]
        package = work / "vox.vsix"
        subprocess.run([*tool, "package", "--no-dependencies", "--no-rewrite-relative-links", "--out", package], cwd=stage, check=True)
        with ZipFile(package) as archive:
            assert archive.testzip() is None
            for path in stage.rglob("*"):
                if path.is_file() and path.name != "package.json":
                    name = "extension/" + path.relative_to(stage).as_posix()
                    if path.name == "README.md":
                        name = "extension/readme.md"
                    if archive.read(name) != path.read_bytes():
                        raise ValueError("different contents in " + name)
        package.replace(result)
    print(result)


if __name__ == "__main__":
    main()
