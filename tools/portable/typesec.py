"""Package the released TypeSec examples and the Vermod law from immutable Git objects."""
import argparse
from hashlib import sha256
import io
from pathlib import Path, PurePosixPath
import subprocess
import tarfile
from zipfile import ZipFile, ZipInfo

TYPESEC = "7bfeef2dc4a7f25f168d73db6b1b9dfee1affb90"  # v1.1.0
VERMOD = "9484a5e5cf72d64d06bd55fc7036d9dcd5ccc104"
ROOT = Path(__file__).resolve().parents[2]
OUTPUT = ROOT / "editors/vscode/example/typesec.zip"
LIBRARIES = {"lib", "memory", "vox", "vox/test", "agent", "codegen", "crypto",
             "receipt/serde", "http", "did", "integrations"}


def selection(name):
    if name == "LICENSE":
        return "typesec/LICENSE"
    if not name.startswith("oxcaml/"):
        return
    path = PurePosixPath(name).relative_to("oxcaml")
    if str(path) in {"dune-project", "memory/conformance_corpus.json", "http/curl_stubs.c",
                     "crypto/README.md", "examples/normalize.sh"}:
        return "typesec/" + str(path)
    if path.parent == PurePosixPath("examples/expected") and path.suffix == ".out":
        return "typesec/" + str(path)
    if str(path.parent) in LIBRARIES or (len(path.parts) == 3 and path.parts[0] == "examples"):
        if path.name == "dune" or path.suffix in {".ml", ".mli"}:
            return "typesec/" + str(path)


def files(repo, commit, select):
    data = subprocess.check_output(["git", "-C", repo, "archive", "--format=tar", commit])
    with tarfile.open(fileobj=io.BytesIO(data)) as tar:
        for item in tar:
            if item.isfile() and (dest := select(item.name)):
                yield dest, tar.extractfile(item).read()


def package(typesec, vermod):
    sources = dict(files(typesec, TYPESEC, selection))
    source = {"LICENSE": "vermod/LICENSE", "antt/memory/specs/Lib.antt": "vermod/Spec.antt",
              "antt/memory/Law.antt": "vermod/Law.antt", "antt/memory/request.json": "vermod/request.json"}
    sources.update(files(vermod, VERMOD, source.get))
    for source, name in (("memory", "verified.ml"), ("vox", "recall.ml")):
        if sources["typesec/" + source + "/" + name] != (ROOT / "examples/typesec" / name).read_bytes():
            raise ValueError(name + " differs between Vox and TypeSec")
    data = io.BytesIO()
    with ZipFile(data, "w") as archive:
        for path, body in sorted(sources.items()):
            info = ZipInfo(path)
            info.external_attr = 0o100644 << 16
            archive.writestr(info, body)
    return data.getvalue()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("typesec", type=Path)
    parser.add_argument("vermod", type=Path)
    parser.add_argument("--write", action="store_true")
    args = parser.parse_args()
    data = package(args.typesec, args.vermod)
    print(len(data), sha256(data).hexdigest())
    if args.write:
        OUTPUT.write_bytes(data)
    elif OUTPUT.read_bytes() != data:
        raise SystemExit("different TypeSec demo sources")
