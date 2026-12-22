"""Build a static Vox download page from an already checked release."""
import argparse
from hashlib import sha256
from html import escape
import io
import json
from pathlib import Path
import re
import shutil
from zipfile import ZipFile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
IMAGE = "vox-antt-linux-amd64.tar.gz"
SOURCES = "vox-antt-debian-sources.tar"


def digest(data):
    return sha256(data).hexdigest()


def render(template, output, values):
    text = (HERE / template).read_text()
    for name, value in values.items():
        text = text.replace("@" + name + "@", value)
    if rest := re.findall(r"@[A-Z_0-9]+@", text):
        raise ValueError(f"unresolved template slots {rest}")
    output.write_text(text)


def build(assets, output, preview):
    version = json.loads((ROOT / "editors/vscode/package.json").read_bytes())["version"]
    driver = json.loads((ROOT / "book.build.json").read_bytes())["version"]["value"]
    if not all(re.fullmatch(r"\d+\.\d+\.\d+", v) for v in (version, driver)):
        raise ValueError("expected release versions")
    if not preview and version != driver:
        raise ValueError("release extension and Guide versions differ")
    filename = "vox-" + version + ".vsix"
    vsix = (assets / filename).read_bytes()
    policy = json.loads((ROOT / "vox/portable.json").read_bytes())["files"]
    with ZipFile(io.BytesIO(vsix)) as archive:
        config = json.loads(archive.read("extension/package.json"))
        if (config["name"], config["publisher"], config["version"]) != ("vox", "querygraph", version):
            raise ValueError("wrong Vox extension")
        with ZipFile(io.BytesIO(archive.read("extension/bin/vox"))) as command:
            project = command.read("source/aurox/dune-project").decode()
            if re.findall(r"^\(version (.+)\)$", project, re.M) != [driver]:
                raise ValueError("command and Guide versions differ")
        for name in ("example/typesec.py", "example/typesec.zip", "example/volume.ml", "example/privacy.ml"):
            archive.getinfo("extension/" + name)
        for name, pin in policy.items():
            if name == SOURCES:
                continue
            data = archive.read("extension/runtime/" + name)
            if digest(data) != pin["sha256"] or len(data) != pin["size"]:
                raise ValueError("unreviewed payload " + name)
        image = archive.read("extension/runtime/" + IMAGE)
    sums = {filename: digest(vsix), IMAGE: digest(image)}
    if not preview:
        published = {}
        for line in (assets / "SHA256SUMS").read_text().splitlines():
            value, key = line.split()
            if key in published:
                raise ValueError("duplicate release checksum")
            published[key] = value
        if not {**sums, SOURCES: policy[SOURCES]["sha256"]}.items() <= published.items():
            raise ValueError("wrong VSIX, AnTT or corresponding source archive")
        if (assets / IMAGE).read_bytes() != image or digest((assets / SOURCES).read_bytes()) != published[SOURCES]:
            raise ValueError("checker and source bytes must match the release")
    values = dict(VERSION=version, DRIVER_VERSION=driver, VSIX_SHA256=sums[filename], IMAGE_SHA256=sums[IMAGE],
                  VSIX_SIZE=f"{len(vsix) / (1024*1024):.1f}", IMAGE_SIZE=f"{len(image) / (1024*1024):.1f}")
    output.mkdir(parents=True, exist_ok=False)
    (output / ".nojekyll").touch()
    for name in ("style.css", "copy.js", "vox.svg"):
        shutil.copyfile(HERE / name, output / name)
    shutil.copyfile(ROOT / "cover/vox-headboard.png", output / "vox-headboard.png")
    (output / filename).write_bytes(vsix)
    (output / IMAGE).write_bytes(image)
    release = output / version
    release.mkdir()
    render("install-cli.sh.in", release / "install-cli.sh", values)
    shutil.copyfile(HERE / "mac-oxcaml.sh", release / "mac-oxcaml.sh")
    for name in ("install-cli.sh", "mac-oxcaml.sh"):
        shutil.copyfile(release / name, output / name)
        sums[name] = digest((output / name).read_bytes())
    # Keep both copy buttons in step with the commands a reader
    # gets in the book. A preview can have its own download URL.
    setup = (HERE / "mac-setup.sh.in").read_text().strip().replace("@VERSION@", version)
    guide = (ROOT / "GUIDE.md").read_text()
    for key, flag in (("MAC_SETUP", ""), ("TYPESEC_SETUP", " --typesec")):
        script = setup.replace("@OPTION@", flag)
        if not preview and guide.count(f"```sh\n{script}\n```") != 1:
            raise ValueError(f"{key} must match the Guide")
        values[key] = escape(script, quote=False)
    render("index.html.in", output / "index.html", values)
    (output / "SHA256SUMS").write_text("".join(f"{value}  {key}\n" for key, value in sorted(sums.items())))
    print(f"Vox {version} {'preview' if preview else 'release'} at {output}")
    print((output / "SHA256SUMS").read_text(), end="")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("assets", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--preview", action="store_true", help="for local VSIX testing before release checksums exist")
    args = parser.parse_args()
    build(args.assets, args.output, args.preview)
