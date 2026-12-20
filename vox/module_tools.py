"""Identify the local tool inputs for reuse of a completed module proof."""
from concurrent.futures import ThreadPoolExecutor
import hashlib
from pathlib import Path
import platform
import re
import shlex
import shutil
import subprocess
import sys

import capture
import replay


def command(*args):
    try:
        return subprocess.check_output(args, text=True, stderr=subprocess.PIPE).strip()
    except subprocess.CalledProcessError as exc:
        raise RuntimeError(exc.stderr or str(exc)) from exc


def file_digest(path):
    # Reading in chunks keeps parallel reads of large archives bounded.
    sha = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            sha.update(chunk)
    return str(path), sha.hexdigest()


def native():
    config = command("ocamlopt.opt", "-config")
    entries = dict(line.split(": ", 1) for line in config.splitlines() if ": " in line)
    if entries["version"] != "5.4.0+ox":
        raise ValueError("expected OxCaml 5.4.0+ox")
    names = ("ocamlopt.opt", "ocamlc.opt", "ocamlrun", "dune", "ocamlfind",
             shlex.split(entries["asm"])[0])
    tools = {}
    for name in names:
        resolved = shutil.which(name)
        if not resolved:
            raise ValueError(f"missing build tool {name}")
        tools[name] = str(Path(resolved).resolve())
    tools["python"] = str(Path(sys.executable).resolve())
    stdlib = Path(entries["standard_library"]).resolve()
    files = set(map(Path, tools.values()))
    files.add(stdlib / "stdlib.cma")
    files.update(stdlib.glob("*.cmx"))
    packages = command("ocamlfind", "query", "-recursive", "-predicates", "byte",
                       "-format", "%d/%a", "compiler-libs.frontend", "yojson")
    libraries = [Path(name).resolve() for name in packages.splitlines() if name]
    files.update(libraries)
    for root in {stdlib, *(lib.parent for lib in libraries)}:
        files.update(root.glob("*.cmi"))
        for name in ("META", "dune-package"):
            if (root / name).is_file():
                files.add(root / name)
    return config, tools, files


def identity(jobs):
    checkout, prefix, frontend, checker = replay.antt_tools()
    config, paths, files = native()
    with ThreadPoolExecutor(max_workers=min(4, jobs)) as pool:
        binaries = pool.submit(command, *prefix, "sha256sum", "--", frontend, checker)
        library = pool.submit(replay.bundle, checkout, {})
        # Overlap Docker startup, Git and the longest archive reads.
        hashes = dict(pool.map(file_digest, sorted(files, key=lambda f: -f.stat().st_size)))
        log = binaries.result().splitlines()
        if len(log) != 2 or any(not re.fullmatch("[a-f0-9]{64}  .+", line) for line in log):
            raise ValueError("could not identify both AnTT tools")
        return dict(host=[platform.system(), platform.machine()], config=capture.digest(config.encode()),
                    paths=paths, tools={tool: hashes[path] for tool, path in paths.items()},
                    archives=capture.identity(hashes), binaries=log, library=library.result()[1])
