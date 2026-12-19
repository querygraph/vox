"""Time only AnTT elaboration and double replay of the V6 and V7 applications.

Run on x86-64 Linux with GNU time. Pass two generated Lib.antt files
from the full release checks. Use a new AnTT cache for every sample.
"""
import argparse
import hashlib
import json
import math
import os
from pathlib import Path
import platform
import re
import statistics
import subprocess
import tempfile
import time

REV = "3237c1496bb7566637d2bacf51c67d8c984d4e56"
SOURCES = {
    "v6": ("974eea75b721347b94d0122d71b92cd900c4a92e1bca7ad7f0b2948ca5fe8fb2", 358),
    "v7": ("ace6f7adcfa276dfa7646c99d9cb400d5c8d4a2b76458c9811b01c8d0493d84e", 391),
}
CONTROL = dict.fromkeys(("first", "second"), SOURCES["v7"])


def sha(data):
    return hashlib.sha256(data).hexdigest()


def plans(rounds, programs):
    sides = tuple(programs)
    for i in range(rounds):
        for jobs in ((1, 8) if i % 2 == 0 else (8, 1)):
            for v in (sides if (i + (jobs == 8)) % 2 == 0 else reversed(sides)):
                yield i, jobs, v


def timed(command, root):
    env = dict(os.environ, ANTT_CACHE_DIR=str(root / "cache"))
    t = time.perf_counter()
    run = subprocess.run(["/usr/bin/time", "-o", "usage", "-f", "%U %S %M", *command],
                         env=env, cwd=root, stdout=subprocess.PIPE,
                         stderr=subprocess.STDOUT, text=True)
    elapsed = time.perf_counter() - t
    if run.returncode or "warning:" in run.stdout:
        raise RuntimeError(run.stdout[-2000:])
    user, system, peak = (root / "usage").read_text().split()
    return dict(seconds=elapsed, cpu=float(user) + float(system), kib=int(peak)), run.stdout


def measure(args):
    programs = CONTROL if args.control else SOURCES
    modules = {v: (args.v7 if args.control else getattr(args, v)).read_bytes() for v in programs}
    for name, source in modules.items():
        if programs[name][0] != sha(source):
            raise ValueError(f"wrong {name} program")
    binaries = [Path(os.environ[k]).resolve() for k in ("ANTT", "ANTT_CORE")]
    digests = [sha(x.read_bytes()) for x in binaries]
    frontend, kernel = binaries
    lib = subprocess.check_output(["git", "-C", os.environ["RATTLE"], "archive", REV,
                                   "antt/lib", "antt/third_party"])
    samples = []
    data = dict(system=platform.system(), machine=platform.machine(), kernel=platform.release(),
                os=platform.freedesktop_os_release()["PRETTY_NAME"], jobs=os.cpu_count(),
                rattle=REV, library=sha(lib), binaries=digests,
                models={v: sha(b) for v, b in modules.items()}, samples=samples)
    for i, jobs, v in plans(args.rounds, programs):
        _, count = programs[v]
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            subprocess.run(["tar", "-xf", "-"], cwd=root, input=lib, check=True)
            (root / "antt-project.json").write_text('{"name":"vox","mounts":{"std":"antt/lib"}}')
            (root / "src").mkdir()
            (root / "src/Lib.antt").write_bytes(modules[v])
            elab, out = timed([frontend, "check", "-j", str(jobs), "src"], root)
            if f"src/Lib.antt: {count} declaration(s) admitted, 0 rejected, 0 with holes" not in out:
                raise ValueError(out[-1600:])
            replay, out = timed([kernel, "--kernel", "both", "-j", str(jobs), "cache"], root)
            if (re.findall(r"^kernel: (\w+)$", out, re.M) != ["new", "proved"]
                    or out.count("not checked: 0 files with statements alone, 0 second files") != 2
                    or "native extensions enabled: none; items that took an answer from native code: 0" not in out
                    or not out.endswith("passed\n")):
                raise ValueError(out[-1600:])
        samples.append(dict(round=i, jobs=jobs, model=v, elaborate=elab, replay=replay))
        print(i, jobs, v, elab, replay, flush=True)
    if digests != [sha(x.read_bytes()) for x in binaries]:
        raise ValueError("binaries changed")
    return data


def comparisons(data):
    """Validate the records before calculating paired ratios."""
    rows = data["samples"]
    rounds, rem = divmod(len(rows), 4)
    programs = CONTROL if data["models"].keys() == CONTROL.keys() else SOURCES
    if (data["rattle"] != REV or data["models"] != {k: v[0] for k, v in programs.items()}
            or data["system"] != "Linux" or data["machine"] != "x86_64"
            or len(data["binaries"]) != 2
            or not all(re.fullmatch(r"[0-9a-f]{64}", h) for h in [*data["binaries"], data["library"]])
            or rem or rounds < 2 or rounds % 2
            or [(r["round"], r["jobs"], r["model"]) for r in rows] != list(plans(rounds, programs))):
        raise ValueError("incomplete or unbalanced comparison")
    for jobs in (1, 8):
        for phase in ("elaborate", "replay"):
            for field in ("seconds", "cpu", "kib"):
                a, b = ([r[phase][field] for r in rows if r["jobs"] == jobs and r["model"] == v]
                        for v in programs)
                if not all(type(x) in (int, float) and math.isfinite(x) and x > 0 for x in a + b):
                    raise ValueError(f"invalid {phase} {field}")
                ratios = [y / x for x, y in zip(a, b, strict=True)]
                yield jobs, phase, field, a, b, ratios


def summarize(data):
    for jobs, phase, field, a, b, ratios in comparisons(data):
        print(jobs, phase, field, "minimum / median",
              *(f"{min(values):.3f} / {statistics.median(values):.3f}" for values in (a, b)),
              f"paired median {statistics.median(ratios):.4f}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("report", type=Path)
    reference = parser.add_mutually_exclusive_group()
    reference.add_argument("--v6", type=Path)
    reference.add_argument("--control", action="store_true", help="compare V7 with itself")
    parser.add_argument("--v7", type=Path)
    parser.add_argument("--rounds", default=6, type=int)
    args = parser.parse_args()
    if args.v6 or args.v7 or args.control:
        if (not ((args.v6 or args.control) and args.v7) or args.rounds < 2
                or args.rounds % 2 or args.report.exists()):
            parser.error("need --v7, --v6 or --control, an even number of rounds and a fresh report")
        record = measure(args)
        list(comparisons(record))
        with args.report.open("x") as f:
            f.write(json.dumps(record, sort_keys=True, indent=2) + "\n")
    summarize(json.loads(args.report.read_bytes()))
