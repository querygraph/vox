"""Prepare the two release builds, the machine record and the fixed inputs."""
import os
from pathlib import Path
import platform
import random
import re
import shutil
import subprocess

import capture
from capture import digest
from units import APP_PARALLEL, HISTOGRAM, ORDERED, PARALLEL, SCHEDULER, STREAM

HERE = Path("vox/bench")
PROGRAM = HERE / "native.exe"
UNITS = (APP_PARALLEL, HISTOGRAM, ORDERED, PARALLEL, SCHEDULER, STREAM)
CPPFLAGS = ("-std=c++17", "-O3", "-march=native", "-pthread")


def command(*args, cwd=None):
    return subprocess.check_output(args, cwd=cwd, text=True).strip()


def machine():
    system = platform.system()
    if system == "Darwin":
        def sysctl(field):
            return command("sysctl", "-n", field)
        cpu = sysctl("machdep.cpu.brand_string")
        memory = int(sysctl("hw.memsize"))
        physical = int(sysctl("hw.physicalcpu"))
        cpus = list(range(int(sysctl("hw.logicalcpu"))))
    elif system == "Linux":
        cpu = next(row.partition(":")[2].strip() for row in Path("/proc/cpuinfo").read_text()
                   .splitlines() if row.startswith("model name"))
        memory = int(Path("/proc/meminfo").read_text().split()[1]) * 1024
        cpus = sorted(os.sched_getaffinity(0))
        physical = None  # The Linux comparison may run inside a VM.
    else:
        raise ValueError(f"Unsupported platform {system}")
    return dict(system=system, release=platform.release(), machine=platform.machine(),
                cpu=cpu, memoryBytes=memory, physical=physical, cpus=cpus,
                compiler=command("ocamlopt", "-version"), dune=command("dune", "--version"),
                compilerSha256=digest(Path(shutil.which("ocamlopt")).read_bytes()),
                python=platform.python_version(), ocamlrunparam=os.getenv("OCAMLRUNPARAM", ""))


def data_files(root):
    # A reproducible permutation avoids a repeated run of 0 through 255.
    block = bytearray(range(256)) * 256
    random.Random(1769).shuffle(block)
    directory = root / "data"
    directory.mkdir()
    files = {k: directory / k for k in ("balanced", "hot", "reader")}
    files["balanced"].write_bytes(bytes(block) * 256)
    files["hot"].write_bytes(b"s" * files["balanced"].stat().st_size)
    files["reader"].write_bytes(Path("lib/ranges.ndjson").read_bytes())
    return files


def source_files():
    paths = [HERE / name for name in ("native.ml", "dune")]
    return {**capture.inputs(), **{p: p.read_bytes() for p in paths}}


def build(destination, snapshot, jobs, observed):
    # DWARF records the absolute compilation directory. Give both clean
    # builds exactly the same path, then move each tree out of the way.
    root = destination.with_name("source")
    root.mkdir()
    capture.write_snapshot(root, snapshot)
    tree = root / "_build/default"
    if observed:
        # Dune can delete undeclared native annotations on a second
        # invocation. Build the executable with all inspected targets.
        capture.build(root, tools=True, reader=True, library=True, extra_targets=[PROGRAM])
        info = capture.capture(root, slots=True, pool=True, reader=True, library=True)
        for unit in UNITS:
            for ext in (".cmx", ".o"):
                path = unit.file(ext)
                if digest((tree / path).read_bytes()) != info["artifacts"][str(path)]:
                    raise ValueError(f"benchmark disagrees with inspector for {path}")
    else:
        flags = {k: v for k, v in os.environ.items() if k not in capture.FLAGS}
        subprocess.run(["dune", "build", "--root", ".", "-j", str(jobs), "--profile=release",
                        "--cache=disabled", "--sandbox=none", PROGRAM], env=flags, cwd=root, check=True)
    root.rename(destination)
    return destination / "_build/default"


def components(trees):
    # Compare complete files, including data, symbols and relocations.
    output = {}
    for unit in UNITS:
        for ext in (".cmx", ".o"):
            path = unit.file(ext)
            hashes = {key: digest((tree / path).read_bytes()) for key, tree in trees.items()}
            if hashes["plain"] != hashes["observed"]:
                raise ValueError(f"Investigate different {path} files: {hashes}")
            output[str(path)] = hashes["observed"]
    return output


def text_digest(program, system):
    """Linkers include timestamps or build IDs outside the executable text."""
    if system == "Darwin":
        sections = command("otool", "-l", program)
        (size, offset), = re.findall(
            r"sectname __text\s+segname __TEXT\s+addr \S+\s+size (\S+)\s+offset (\d+)",
            sections)
        code = program.read_bytes()[int(offset):][:int(size, 16)]
        if len(code) != int(size, 16):
            raise ValueError("truncated Mach-O text section")
    else:
        target = program.with_suffix(".text")
        subprocess.run(["objcopy", "-O", "binary", "--only-section=.text",
                        program, target], check=True)
        code = target.read_bytes()
    if not code:
        raise ValueError("empty text section")
    return digest(code)


def cpp(root):
    path = root / "cpp"
    compiler = os.environ.get("CXX", "c++")
    source = HERE / "histogram.cpp"
    subprocess.run([compiler, *CPPFLAGS, source, "-o", path], check=True)
    return path, dict(version=command(compiler, "--version").splitlines()[0],
                      flags=CPPFLAGS, source=digest(source.read_bytes()))
