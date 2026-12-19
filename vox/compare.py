"""Time the same captured arithmetic on one Linux host. Never publish a verdict."""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile

from bench.edits import variants
from bench.stats import paired
from capture import OUT, TOOLS, digest, publish
from contracts import arithmetic
import policy
import replay

BENCH = TOOLS / "bench"
PHASES = ("original", "clean", "unchanged", "body", "interface")
BACKENDS = ("lean", "antt")


def timing(line, name):
    label, wall, user, system, rss = line.split()
    cpu = float(user) + float(system)
    if (label != name or not (0 < float(wall) < float("inf")) or int(rss) <= 0
            or not (0 <= float(user) <= cpu < float("inf"))):
        raise ValueError("invalid timing " + line)
    return dict(seconds=float(wall), cpu=cpu, rssKiB=int(rss))


def declarations(output):
    line, = re.findall(r"^src/Lib\.antt: (.*)$", output, re.M)
    admitted = re.fullmatch(r"([1-9]\d*) declaration\(s\) admitted(.*)", line)
    if not admitted:
        raise ValueError("missing AnTT declarations " + line)
    n = int(admitted[1])
    status = admitted[2]
    if status.startswith(" (unchanged since it was last checked,"):
        return n, 0
    verdict = re.fullmatch(r", 0 rejected, 0 with holes(?:; (\d+) from the cache ON TRUST, .*)?", status)
    if not verdict or int(verdict[1] or 0) > n:
        raise ValueError("AnTT frontend failed " + line)
    return n, n - int(verdict[1] or 0)


def sample(backend, source, output):
    if "warning:" in output or "error:" in output:
        raise ValueError("unexpected diagnostic")
    front, front_time, kernel, kernel_time, tail = re.split(r"^@@time (.*)\n", output, flags=re.M)
    if tail.strip():
        raise ValueError("unexpected output " + tail[:160])
    elab = timing(front_time, "frontend")
    check = timing(kernel_time, "kernel")
    if backend == "lean":
        policy.audit_lean(front)
        policy.exact("lean", policy.LEAN_CLAIMS, policy.lean_statements(front))
        if kernel.splitlines().count("replaying Vox") != 1:
            raise ValueError("missing Lean replay")
        # Direct CLI invocations re-elaborate the whole module. Count source
        # theorems separately from definitions and generated recursors.
        audit = dict(theorems=len(re.findall(rb"^theorem ", source, re.M)), modules=1)
    elif backend == "antt":
        _, closure = policy.audit_kernels(kernel.rstrip() + "\n", arithmetic.claims)
        total, fresh = declarations(front)
        items, = re.findall(r"^checked: ([1-9]\d*) items$", kernel, re.M)
        audit = dict(declarations=total, elaborated=fresh, kernelItems=int(items), closure=closure)
    else:
        raise ValueError("unknown backend " + backend)
    return dict(frontend=elab, kernel=check, audit=audit,
                seconds=elab["seconds"] + check["seconds"],
                cpu=elab["cpu"] + check["cpu"], rssKiB=max(elab["rssKiB"], check["rssKiB"]))


def parse(output, workers, rounds, files):
    header, *blocks = output.split("@@sample ")
    if policy.LEAN_COMMIT not in header or "Linux" not in header or not output.endswith("@@finished\n"):
        raise ValueError("incomplete comparison or unreviewed host")
    hashes = re.findall(r"^([0-9a-f]{64})  .+$", header, re.M)
    if len(hashes) != 4:
        raise ValueError("missing prover digests")
    samples = []
    for j in workers:
        for i in range(rounds + 1):
            for b in BACKENDS if i % 2 else reversed(BACKENDS):
                for phase in PHASES:
                    key = f"{j} {i} {b} {phase}"
                    if not blocks:
                        raise ValueError("missing " + key)
                    label, _, body = blocks.pop(0).partition("\n")
                    if label != key:
                        raise ValueError(f"expected {key}, got {label}")
                    source = files[("clean" if phase == "unchanged" else phase) + "." + b]
                    result = sample(b, source, body.removesuffix("@@finished\n"))
                    samples.append(dict(jobs=j, round=i, backend=b, phase=phase, **result))
    if blocks:
        raise ValueError("unexpected trailing samples")
    return samples, dict(binaries=dict(zip(("antt", "antt-core", "lean", "leanchecker"), hashes)),
                         system=header.strip().splitlines()[4:])


def summary(samples, workers):
    results = {}
    for j in workers:
        for phase in PHASES:
            rows = [r for r in samples if r["jobs"] == j and r["round"] and r["phase"] == phase]
            sides = [[r for r in rows if r["backend"] == b] for b in BACKENDS]
            table = {}
            for key in ("seconds", "cpu", "rssKiB", "frontend", "kernel"):
                table[key] = paired(*[[r[key]["seconds"] if key in ("frontend", "kernel")
                                      else r[key] for r in side] for side in sides])
            results[f"{j}-{phase}"] = table
            wall = table["seconds"]
            print(f"{j:2d} {phase:10s} Lean {wall['a']['median']:.3f}s "
                  f"AnTT {wall['b']['median']:.3f}s paired {wall['ratio']:.3f}")
    return results


def compare(jobs, rounds):
    if min(jobs, rounds) < 1:
        raise ValueError("positive jobs and rounds required")
    p, build = replay.load()
    workers = sorted({1, jobs})
    root = Path(tempfile.mkdtemp(prefix="comparison-", dir=OUT))
    print("Comparison inputs and log:", root, flush=True)
    files = {"measure.c": (BENCH / "measure.c").read_bytes()}
    for b in BACKENDS:
        for phase, code in variants(b, replay.render(p, b)).items():
            files[phase + "." + b] = code
    for path, content in files.items():
        (root / path).write_bytes(content)
    repo, command, frontend, checker = replay.antt_tools()
    payload, library = replay.bundle(repo, files)
    show = [item for name in arithmetic.claims for item in ("--show", "vox." + name)]
    script = (BENCH / "provers.sh").read_text()
    (root / "provers.sh").write_text(script)
    args = [*command, "sh", "-c", script, "vox", frontend, checker,
            os.environ.get("VOX_LEAN_BIN", ""), " ".join(map(str, workers)), str(rounds), *show]
    with (root / "log").open("wb") as log:
        result = subprocess.run(args, cwd=root, input=payload, stdout=log, stderr=subprocess.STDOUT)
    output = (root / "log").read_text()
    if result.returncode:
        raise RuntimeError(output[-1500:])
    samples, host = parse(output, workers, rounds, files)
    if replay.load() != (p, build):
        raise ValueError("inputs changed during comparison")
    results = summary(samples, workers)
    mutations = json.loads((OUT / "model.json").read_bytes())["mutations"]
    report = dict(buildId=build, mutations=mutations, library=library, rattle=policy.RATTLE,
                  lean=policy.LEAN_COMMIT, workers=workers, rounds=rounds, host=host,
                  directory=root.name, samples=samples, results=results,
                  files={path.name: digest(path.read_bytes()) for path in root.iterdir()})
    publish(root / "report.json", report)
    publish(OUT / "comparison.json", report)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("-j", type=int, required=True)
    parser.add_argument("--rounds", type=int, required=True)
    args = parser.parse_args()
    compare(args.j, args.rounds)
