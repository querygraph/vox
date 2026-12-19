"""Fast feedback from native build dependencies. No verdict is reused here."""
from dataclasses import dataclass
import fcntl
from functools import lru_cache
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

from capture import OUT, build_targets, digest, fingerprint, identity, inputs, publish, write_snapshot
import diagnostics
from evidence import directory, read
from units import EDITOR_RULES


# Only for repeated diagnostics in one process. Approval and evidence
# verification always hash the bytes directly, ignoring these caches.
def stamp(path):
    s = path.stat()
    return path, s.st_dev, s.st_ino, s.st_size, s.st_mtime_ns, s.st_ctime_ns


class Buffers:
    """Share immutable source bytes between requests in an editor session.
    Retain only the current version of each file, including on deletion.
    """
    def __init__(self):
        self.files = {}
        # Only the editor owns this state. Keep a single complete report
        # that passed the arithmetic examples, never a failing source span.
        self.passing_arithmetic = None

    def snapshot(self):
        files = {}

        def read_file(path):
            key = stamp(path)
            old = self.files.get(path)
            data = old[1] if old and old[0] == key else path.read_bytes()
            files[path] = key, data
            return data

        snapshot = inputs(read=read_file)
        self.files = files
        return snapshot


@lru_cache(maxsize=256)
def file_digest(key):
    return digest(key[0].read_bytes())


@lru_cache(maxsize=32)
def arguments(exe, annotation):
    return json.loads(subprocess.check_output([exe[0], "arguments", annotation[0]]))


def same_dependencies(saved, current, source):
    # Retyping just this buffer is sound for diagnostics only while
    # its dependencies stay frozen. A changed .mli forces a fresh build.
    edits = {str(source)}
    if source.name == "parallel.ml":
        edits.update(("lib/parallel.ml", "aurox/parallel.ml"))
    return all(saved.get(k) == current.get(k) for k in (saved.keys() | current.keys()) - edits)


@dataclass(frozen=True)
class Workspace:
    source: Path
    tree: Path

    def retype(self, unit, kinds, text):
        info = arguments(stamp(self.tree / "vox/inspect.exe"), stamp(self.tree / unit.annotation))
        return unit.retype(self.source, kinds, info, text, tree=self.tree)


def published(out, current, source, compiler):
    pointer = read(out / "latest.json")
    root = directory(out / "evidence", pointer["evidence"])
    manifest = read(root / "manifest.json")
    capture = read(root / "capture.json")
    if (pointer["evidence"] != identity(manifest)
            or manifest["files"]["capture.json"] != digest((root / "capture.json").read_bytes())
            or capture["compiler"]["sha256"] != compiler
            or not same_dependencies(capture["inputs"], current, source)):
        return None
    ws = Workspace(root / "source", root / "native")
    for filename, expected in capture["artifacts"].items():
        if filename.endswith((".cmt", ".cmti", ".cmi", "/inspect.exe")):
            if file_digest(stamp(ws.tree / filename)) != expected:
                return None
    return ws


def dependencies(root, tree):
    """Keep just the inspector, the input arguments and the typing environment."""
    yield tree / "vox/inspect.exe"
    for unit, _ in EDITOR_RULES.values():
        yield tree / unit.annotation
    for folder in ("lib/.leanox_core.objs", "vox/.probe.eobjs", "aurox/.aurox.objs"):
        yield from (tree / folder / "byte").glob("*.cmi")
    # Unit.retype uses the presence of a source interface to distinguish
    # explicit signatures from ones inferred anew for each buffer.
    for folder in ("lib", "vox", "aurox"):
        yield from (root / folder).glob("*.mli")


def cached(cache, snapshot, source, current, version):
    dest = cache / "dependencies"
    index_path = dest / "vox-editor.json"
    ws = Workspace(dest, dest / "_build/default")
    try:
        index = read(index_path)
        if (index["compiler"] == version and same_dependencies(index["inputs"], current, source)
                and index["files"] == {str(p.relative_to(dest)): file_digest(stamp(p))
                                       for p in dependencies(dest, ws.tree)}):
            return ws
    except (OSError, KeyError, ValueError, TypeError):
        pass
    with tempfile.TemporaryDirectory(dir=cache) as tmp:
        tmp = Path(tmp)
        root = tmp / "build"
        write_snapshot(root, snapshot)
        try:
            # Request the objects that produce the annotations, skipping
            # application links and test executables on the editor path.
            targets = [unit.file(".cmi" if source.suffix == ".mli" else ".cmx")
                       for source, (unit, _) in EDITOR_RULES.items()]
            build_targets(root, ["vox/inspect.exe", *targets], quiet=True)
        except subprocess.CalledProcessError as e:
            raise diagnostics.typing(source, e.stderr or e.stdout) from None
        ready = tmp / "ready"
        files = {}
        for p in dependencies(root, root / "_build/default"):
            rel = p.relative_to(root)
            files[str(rel)] = digest(p.read_bytes())
            (ready / rel).parent.mkdir(parents=True, exist_ok=True)
            os.replace(p, ready / rel)
        publish(ready / index_path.name, dict(compiler=version, inputs=current, files=files))
        if index_path.is_file():
            os.replace(dest, tmp / "previous")
        os.replace(ready, dest)
    return ws


def retype(snapshot, unit, kinds, text):
    source = unit.source
    compiler = shutil.which("ocamlopt.opt")
    if not compiler:
        raise FileNotFoundError("OxCaml required. Run vox doctor.")
    version = file_digest(stamp(Path(compiler)))
    current = fingerprint(snapshot)
    try:
        ws = published(OUT, current, source, version)
    except (OSError, KeyError, ValueError, TypeError):
        ws = None
    if ws:
        return ws.retype(unit, kinds, text)
    cache = (OUT / "editor").resolve()
    cache.mkdir(parents=True, exist_ok=True)
    # A CLI query and a long-lived language server can share one bounded
    # workspace. A replacement cannot strand an in-flight reader.
    with (cache / "lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        ws = cached(cache, snapshot, source, current, version)
        return ws.retype(unit, kinds, text)
