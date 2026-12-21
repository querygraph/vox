"""Reuse a reviewed AnTT build. Never invoke Cargo or bootstrap a compiler."""
import io
from pathlib import Path
import subprocess
import tarfile
import tomllib

from artifacts import SOURCES, digest, pinned


def crates(lock, cache):
    for item in tomllib.loads(lock.decode())["package"]:
        if "checksum" not in item:
            continue
        name = f"{item['name']}-{item['version']}"
        path = next(cache.glob("*/" + name + ".crate"), None)
        if not path:
            raise ValueError("missing Cargo archive for " + name)
        data = pinned(path, item["checksum"])
        found = False
        with tarfile.open(fileobj=io.BytesIO(data)) as crate:
            for member in crate:
                leaf = Path(member.name).name
                if not member.isfile():
                    continue
                if leaf.upper().startswith(("LICENSE", "COPYRIGHT", "AUTHORS", "NOTICE")):
                    found = True
                elif leaf != "Cargo.toml":
                    continue
                yield "crates/" + member.name, crate.extractfile(member).read()
        if not found:
            raise ValueError("missing notices for " + name)


def notices(root, read, rust, cache):
    yield "NOTICE", read("NOTICE")
    for leaf in ("LICENSE", "NOTICE.md", "rust-toolchain.toml", "Cargo.toml", "Cargo.lock"):
        yield "antt/" + leaf, read("antt/" + leaf)
    yield from crates(read("antt/Cargo.lock"), cache)
    for path in [rust / "COPYRIGHT-library.html", *(rust / "licenses").glob("*.txt")]:
        yield "rust/" + str(path.relative_to(rust)), path.read_bytes()
    for url, sha in SOURCES["musl"].items():
        data = pinned(root / Path(url).name, sha)
        with tarfile.open(fileobj=io.BytesIO(data)) as musl:
            yield "musl/COPYRIGHT", musl.extractfile("musl-1.2.5/COPYRIGHT").read()


def checker(root, binaries, repo, rust, cache):
    revision = SOURCES["rattle"]

    def git(*args):
        return subprocess.check_output(["git", "-C", repo, *args])

    library = git("archive", revision, "antt/lib", "antt/third_party")
    if digest(library) != SOURCES["library"]:
        raise ValueError("different AnTT library archive")
    files = {"antt/library.tar": library}
    for name, sha in SOURCES["executables"].items():
        files["antt/bin/" + name] = pinned(binaries / name, sha)
    for name, data in notices(root, lambda name: git("show", revision + ":" + name), rust, cache):
        files["usr/share/doc/vox-antt/" + name] = data
    return files, {"antt/bin/" + name for name in SOURCES["executables"]}
