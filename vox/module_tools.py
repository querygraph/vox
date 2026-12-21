"""Identify the local tool inputs for reuse of a completed module proof."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import platform
import re
import shlex
import shutil
import subprocess
import sys

import capture
import compiler_build
import portable
import replay


def command(*args):
    try:
        return subprocess.check_output(args, text=True, stdin=subprocess.DEVNULL, stderr=subprocess.PIPE).strip()
    except subprocess.CalledProcessError as exc:
        raise RuntimeError(exc.stderr or str(exc)) from exc


def digest_group(files):
    # Each worker keeps one private buffer across its share of the
    # compiler, archives and interfaces. Never share the hash state.
    buffer = capture.tool_buffer()
    return {str(path): capture.file_digest(path, buffer) for path in files}


def digests(files, pool, workers):
    # Spread the largest archives across the workers. A task per tiny
    # interface would make them contend for the executor's queue.
    ordered = sorted(files, key=lambda f: -f.stat().st_size)
    groups = (ordered[i::workers] for i in range(workers))
    hashes = {}
    for result in pool.map(digest_group, groups):
        hashes.update(result)
    return hashes


def native():
    config = command("ocamlopt.opt", "-config")
    entries = dict(line.split(": ", 1) for line in config.splitlines() if ": " in line)
    if entries["version"] != "5.4.0+ox":
        raise ValueError("expected OxCaml 5.4.0+ox")
    names = ("ocamlopt.opt", "ocamlc.opt", "ocamlrun", shlex.split(entries["asm"])[0])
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
    if Path(command("ocamlc.opt", "-where")).resolve() != stdlib:
        raise ValueError("use the same OxCaml switch for ocamlc and ocamlopt")
    frontend = stdlib / "compiler-libs"
    files.update(frontend / name for name in compiler_build.LIBRARIES)
    for root in (stdlib, frontend):
        files.update(root.glob("*.cmi"))
    for name in ("runtime-launch-info", "ld.conf"):
        if (stdlib / name).is_file():
            files.add(stdlib / name)
    return config, tools, files


def identity(jobs):
    config, paths, files = native()
    workers = min(4, jobs)
    with ThreadPoolExecutor(max_workers=workers) as pool:
        if portable.active():
            image = pool.submit(portable.identity)
        else:
            image = None
            checkout, prefix, frontend, checker = replay.antt_tools()
            binaries = pool.submit(command, *prefix, "sha256sum", "--", frontend, checker)
            sources = pool.submit(replay.bundle, checkout, {})
        # Overlap checking the prover with the longest archive reads.
        hashes = digests(files, pool, workers)
        if image:
            log, library = image.result()
        else:
            log, library = binaries.result().splitlines(), sources.result()[1]
        if len(log) != 2 or any(not re.fullmatch("[a-f0-9]{64}  .+", line) for line in log):
            raise ValueError("could not identify both AnTT tools")
        return dict(host=[platform.system(), platform.machine()], config=capture.digest(config.encode()),
                    paths=paths, tools={tool: hashes[path] for tool, path in paths.items()},
                    archives=capture.identity(hashes), binaries=log, library=library)
