"""Package a VS Code extension whose bundled command matches the Aurox release."""
from hashlib import sha256
import io
from pathlib import Path
import tarfile
import json
import os
import subprocess
import tempfile
from zipfile import ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parents[1]
HERE = ROOT / "editors/vscode"
OUTPUT = ROOT / "_build/vscode"
METADATA = {"extension.vsixmanifest", "[Content_Types].xml"}


def manifest():
    return json.loads((HERE / "package.json").read_bytes())


def filename():
    return "vox-" + manifest()["version"] + ".vsix"


PINS = json.loads((ROOT / "vox/portable.json").read_bytes())["files"]
IMAGE = "vox-antt-linux-amd64.tar.gz"
SOURCES = "vox-antt-debian-sources.tar"


def payload(name):
    directory = os.environ.get("VOX_BUNDLE_DIR")
    if not directory:
        raise ValueError("Set VOX_BUNDLE_DIR to the reviewed release files. See tools/portable/README.md.")
    data = (Path(directory) / name).read_bytes()
    pin = PINS[name]
    if len(data) != pin["size"] or sha256(data).hexdigest() != pin["sha256"]:
        raise ValueError("unreviewed portable input " + name)
    return data


def include_bundle(files):
    config = manifest()
    members = {}
    for name, pin in PINS.items():
        if name == SOURCES:
            continue
        data = payload(name)
        dest = "runtime/" + name
        files[dest] = data
        config["files"].append(dest)
        if name != IMAGE:
            with tarfile.open(fileobj=io.BytesIO(data)) as archive:
                members[name] = dict(pin, members={
                    path: sha256(archive.extractfile(path).read()).hexdigest()
                    for path in ("bin/python3.13", "lib/python313.zip")})
    config["voxBundle"] = members
    files["package.json"] = (json.dumps(config, indent=2, ensure_ascii=False) + "\n").encode()


def listed():
    """The files named in the manifest. The shared core is the only folder."""
    for name in manifest()["files"]:
        yield from sorted(p.relative_to(HERE).as_posix() for p in (HERE / name).glob("*.js")) if name == "core" else [name]


def contents(driver):
    """Ship only the files named in the manifest, never the whole checkout."""
    files = {"package.json": (HERE / "package.json").read_bytes()}
    for name in listed():
        if Path(name).is_absolute() or ".." in Path(name).parts or name in files:
            raise ValueError(f"unexpected VSIX input {name}")
        path = {"LICENSE.txt": ROOT / "LICENSE", "bin/vox": driver}.get(name, HERE / name)
        files[name] = path.read_bytes()
    if os.environ.get("VOX_BUNDLE_DIR"):
        include_bundle(files)
    return files


def check(archive, driver):
    expected = {"extension/" + ("readme.md" if k == "README.md" else k): v
                for k, v in contents(driver).items()}
    names = sorted(set(expected) | METADATA)
    if sorted(archive.namelist()) != names:
        raise ValueError("unexpected, missing or duplicate VSIX members")
    for name, data in expected.items():
        if archive.read(name) != data:
            raise ValueError("different contents in " + name)
    spec = archive.read("extension.vsixmanifest").decode()
    version = manifest()["version"]
    if f'Id="vox" Version="{version}" Publisher="querygraph"' not in spec:
        raise ValueError("different VSIX extension id or version")
    return names


def package(output, driver):
    """Use VSCE for metadata. Fix ZIP order, timestamps and modes on every host."""
    output.mkdir(parents=True, exist_ok=True)
    result = output / filename()
    tool = [os.environ["VSCE"]] if "VSCE" in os.environ else [
        "npx", "--yes", "--package=@vscode/vsce@4.1.1", "--", "vsce"]
    with tempfile.TemporaryDirectory(dir=output, prefix="vsix-") as tmp:
        work = Path(tmp)
        stage = work / "extension"
        for name, data in contents(driver).items():
            target = stage / name
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(data)
        raw = work / "raw.vsix"
        subprocess.run([*tool, "package", "--no-dependencies", "--no-rewrite-relative-links",
                        "--out", raw], cwd=stage, check=True)
        canonical = work / filename()
        with ZipFile(raw) as archive, ZipFile(canonical, "w") as fixed:
            for name in check(archive, driver):
                # The command is already compressed. Store each member so ZIP
                # output is independent of the zlib used by the local Node.
                info = ZipInfo(name)
                info.external_attr = (0o100755 if name == "extension/bin/vox" else 0o100644) << 16
                fixed.writestr(info, archive.read(name))
        with ZipFile(canonical) as archive:
            check(archive, driver)
        canonical.replace(result)
    return result
