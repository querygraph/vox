"""Obtain the pinned public inputs for a packaging build. Never run a compiler."""
import argparse
from pathlib import Path
import subprocess
import tempfile
import tomllib

from artifacts import SOURCES, pinned


def fetch(path, url, sha):
    path.parent.mkdir(parents=True, exist_ok=True)
    if not path.exists():
        print("Fetching", path.name, flush=True)
        with tempfile.TemporaryDirectory(dir=path.parent) as work:
            file = Path(work) / "input"
            subprocess.run(["curl", "--fail", "--location", "--retry", "2",
                            "--proto", "=https", "--silent", "--show-error",
                            "--output", file, url], check=True)
            pinned(file, sha)
            file.replace(path)
    pinned(path, sha)


def prepare(inputs, rattle):
    for family, suffix in (("python", ".tar.gz"), ("pythonFull", ".tar.zst")):
        for name, item in SOURCES[family].items():
            fetch(inputs / (name + suffix), item["url"], item["sha256"])
    deb = inputs / "deb-13"
    for folder, group in ((deb, "debian"), (inputs, "musl")):
        for url, sha in SOURCES[group].items():
            fetch(folder / Path(url).name, url, sha)
    lock = subprocess.check_output(["git", "-C", rattle, "show", SOURCES["rattle"] + ":antt/Cargo.lock"])
    for item in tomllib.loads(lock.decode())["package"]:
        if "checksum" in item:
            name = item["name"]
            leaf = f"{name}-{item['version']}.crate"
            fetch(inputs / "cargo/registry" / leaf, f"https://static.crates.io/crates/{name}/{leaf}",
                  item["checksum"])
    licenses = deb / "licenses"
    licenses.mkdir(exist_ok=True)
    if not all((licenses / path).exists() for path in SOURCES["debianNotices"]):
        tag = SOURCES["debianImage"]
        container = subprocess.check_output(["docker", "create", "--platform", "linux/amd64",
                                             "--network", "none", tag, "true"], text=True).strip()
        try:
            for name in SOURCES["debianNotices"]:
                member = ("doc/gcc-14-base/copyright" if name == "gcc-14-copyright"
                          else "common-licenses/" + name)
                subprocess.run(["docker", "cp", container + ":/usr/share/" + member,
                                licenses / name], check=True)
        finally:
            subprocess.run(["docker", "rm", container], check=True)
    for path, expected in SOURCES["debianNotices"].items():
        pinned(licenses / path, expected)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--inputs", required=True, type=Path)
    parser.add_argument("--rattle", required=True, type=Path)
    prepare(**vars(parser.parse_args()))
