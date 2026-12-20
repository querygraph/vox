"""Link a vault client to the exact native modules in local Vox evidence."""
import argparse
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path.insert(0, str(ROOT / "vox"))

from capture import OUT, digest
import evidence
from units import QUERIES, RANKED, RECALL, VERIFIED

CLIENTS = (VERIFIED, RECALL, RANKED, QUERIES)


def checked_bundle(identifier=None):
    if Path.cwd().resolve() != ROOT:
        raise ValueError("run this check from the Vox root")
    folder = evidence.verify(OUT, identifier).resolve()
    manifest = evidence.read(folder / "manifest.json")
    if manifest["profile"] != "vox":
        raise ValueError("run vox check in a complete checkout")
    return folder


def link(work, bundle, sources, output):
    # Work on private copies. A stale archive that merely exports the
    # same signature must not supply the traversal to this executable.
    native = bundle / "native"
    artifacts = evidence.read(bundle / "capture.json")["artifacts"]

    def stage(name):
        path = native / name
        content = path.read_bytes()
        if digest(content) != artifacts[str(name)]:
            raise ValueError("changed native artifact " + str(name))
        dest = work / path.name
        dest.write_bytes(content)
        return dest

    library = stage("aurox/aurox.cmxa")
    archive = stage("aurox/aurox.a")
    for directory in ("aurox/.aurox.objs/byte", RECALL.obj.parent.parent / "byte"):
        for interface in (native / directory).glob("*.cmi"):
            stage(interface.relative_to(native))
    for item in (native / "aurox/.aurox.objs/native").glob("*.cmx"):
        stage(item.relative_to(native))
    for unit in CLIENTS:
        stage(unit.file(".cmx"))
        stage(unit.file(".o"))
    objects = sorted((native / "aurox/.aurox.objs/native").glob("*.o"))
    names = subprocess.check_output(["ar", "-t", archive], text=True).splitlines()
    if sorted(n for n in names if n.endswith(".o")) != [p.name for p in objects]:
        raise ValueError("different object list in the Aurox archive")
    for member in objects:
        content = subprocess.check_output(["ar", "-p", archive, member.name])
        if content != stage(member.relative_to(native)).read_bytes():
            raise ValueError("different archive member " + member.name)
    for source in sources:
        shutil.copyfile(source, work / source.name)
    for name in ("typesec", "typesec.memory"):
        version = subprocess.check_output(
            ["ocamlfind", "query", "-format", "%v", name], text=True).strip()
        if version != "1.1.0":
            raise ValueError(f"expected {name} 1.1.0, found {version}")
    binary = work / output
    subprocess.run(["ocamlfind", "ocamlopt", "-O3", "-package", "typesec.memory", "-linkpkg",
                    "-open", "Dune__exe", library.name, *(u.file(".cmx").name for u in CLIENTS),
                    *(s.name for s in sources), "-o", binary], cwd=work, check=True)
    return binary


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--evidence", help="local evidence ID, using the latest by default")
    bundle = checked_bundle(parser.parse_args().evidence)
    print("Vox evidence", bundle.name, flush=True)
    with tempfile.TemporaryDirectory(prefix="vox-vault-") as tmp:
        work = Path(tmp).resolve()
        sources = ("vault_adapter.ml", "fixture.ml", "ranked_store.ml", "batch_vault.ml",
                   "test_store.ml", "test_batch.ml", "test_vault.ml")
        binary = link(work, bundle, [HERE / name for name in sources], "test_vault")
        subprocess.run([binary], cwd=work, check=True, timeout=120)


if __name__ == "__main__":
    main()
