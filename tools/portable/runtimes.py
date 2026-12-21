"""Build a small private driver runtime without pip, Tk or a host installation."""
import argparse
import io
from pathlib import Path
import subprocess
import tarfile
from zipfile import ZipFile, ZipInfo

from artifacts import SOURCES, archive, compress, digest, pinned


def runtime(inputs, platform):
    source = SOURCES["python"][platform]
    notices = SOURCES["pythonFull"][platform]
    data = pinned(inputs / (platform + ".tar.gz"), source["sha256"])
    full = pinned(inputs / (platform + ".tar.zst"), notices["sha256"])
    # The stripped binary is a complete interpreter. Its standard library
    # can live in a single zip next to it. All native modules used by Vox
    # are built in. Leave out Berkeley DB, GUI modules and package installers.
    exe = "bin/python3.13"
    files = {}
    standard = io.BytesIO()
    with tarfile.open(fileobj=io.BytesIO(data)) as src, ZipFile(standard, "w") as out:
        for member in src:
            if not member.isfile():
                continue
            if member.name == "python/" + exe:
                files[exe] = src.extractfile(member).read()
            if not member.name.startswith("python/lib/python3.13/"):
                continue
            relative = member.name.removeprefix("python/lib/python3.13/")
            if relative.split("/")[0] in ("site-packages", "lib-dynload", "ensurepip",
                                           "idlelib", "tkinter", "turtledemo", "dbm", "test"):
                continue
            if relative.endswith(".py"):
                out.writestr(ZipInfo(relative), src.extractfile(member).read())
    if exe not in files:
        raise ValueError("missing runtime executable for " + platform)
    files["lib/python313.zip"] = standard.getvalue()
    files["lib/python3.13/lib-dynload/.empty"] = b""
    raw = subprocess.check_output(["zstd", "-qdc"], input=full)
    with tarfile.open(fileobj=io.BytesIO(raw)) as src:
        for member in src:
            if member.name.startswith("python/licenses/") and member.isfile():
                files[member.name.removeprefix("python/")] = src.extractfile(member).read()
    if "licenses/LICENSE.cpython.txt" not in files:
        raise ValueError("missing runtime license for " + platform)
    files["README.txt"] = (
        "Vox uses the unchanged CPython executable and a selection of the standard library.\n"
        "Astral python-build-standalone supplies the executable and notices.\n"
        + source["url"] + "\n" + notices["url"] + "\n").encode()
    return compress(archive(files, {exe}))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--inputs", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    for host in SOURCES["python"]:
        data = runtime(args.inputs, host)
        name = host + ".tar.gz"
        (args.output / name).write_bytes(data)
        print(name, len(data), digest(data), flush=True)
