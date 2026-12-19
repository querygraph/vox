"""Instantiate reviewed proof templates with captured constructor data."""
import argparse
import io
import json
import os
from pathlib import Path
import re
import subprocess
import tarfile
import tempfile
import time

from capture import OUT, TOOLS, identity, inputs, digest, publish
from model import program

RATTLE = "3237c1496bb7566637d2bacf51c67d8c984d4e56"
LEAN_AXIOMS = {"propext", "Quot.sound", "Classical.choice"}


def validate(capture, report):
    build = {k: v for k, v in capture.items() if k not in ("buildId", "tests", "measurements")}
    if identity(build) != report["buildId"] or report["buildId"] != capture["buildId"]:
        raise ValueError("capture and model have different build identities")
    if capture["inputs"] != {str(p): digest(b) for p, b in inputs().items()}:
        raise ValueError("stale capture inputs")
    p = program(capture)
    if json.loads(json.dumps(p)) != report["program"]:
        raise ValueError("model does not match capture")
    return p, report["buildId"]


def load():
    return validate(json.loads((OUT / "capture.json").read_bytes()),
                    json.loads((OUT / "model.json").read_bytes()))


def numeral(n):
    if n == 0:
        return "zero"
    half = "zero" if n == 1 else f"(twiceNat {numeral(n // 2)})"
    return f"(suc {half})" if n % 2 else half


def term(tree, backend):
    if type(tree) is int:
        return str(tree) if backend == "lean" else numeral(tree)
    op, *args = tree
    name = "arg" if op == "var" else op
    if backend == "lean":
        name = "." + name
    return "(" + " ".join([name] + [term(a, backend) for a in args]) + ")"


def render(p, backend):
    if backend in ("slots", "mailbox"):
        return (TOOLS / f"proofs/{backend.title()}.antt").read_bytes()
    if backend == "init":
        # Each proof fragment starts with one import paragraph. AnTT
        # requires all imports before the first declaration in a module.
        imports, bodies = [], []
        for name in ("Claims", "Schedule", "Slots", "Init"):
            header, _, body = (TOOLS / f"proofs/{name}.antt").read_bytes().partition(b"\n\n")
            imports.append(header)
            bodies.append(body)
        return b"\n".join([*imports, render(p, "antt"), *bodies])
    template = (TOOLS / f"check.{backend}.in").read_text()
    if backend == "lean":
        template = Path("proofs/Scheduler.lean").read_text() + template
    for name, slot in [("chunks", "@COUNT@"), ("range", "@RANGE@")]:
        if template.count(slot) != 1:
            raise ValueError("missing or ambiguous slot " + slot)
        template = template.replace(slot, term(p[name], backend))
    return template.encode()


def checked_source(backend, p, source):
    if render(p, backend) != source:
        raise ValueError("program or contract mismatch")


def run(command, root, *, env=None, payload=None):
    result = subprocess.run(command, input=payload, cwd=root, env=env,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    with (root / "log").open("ab") as log:
        log.write(result.stdout)
    if result.returncode:
        raise RuntimeError(result.stdout.decode()[-3000:])
    return result.stdout.decode()


def lean(root, source, jobs):
    pin = Path("lean-toolchain").read_text().strip()
    env = dict(os.environ, ELAN_TOOLCHAIN=pin, LEAN_PATH=str(root.resolve()))
    version = run(["lean", "--version"], root, env=env)
    (root / "Vox.lean").write_bytes(source)
    output = run(["lean", "-j", str(jobs), "-o", "Vox.olean", "Vox.lean"], root, env=env)
    if "warning:" in output:
        raise ValueError(output)
    axioms = audit_lean(output)
    replay = run(["leanchecker", "-v", "Vox"], root, env=env)
    if "replaying Vox" not in replay:
        raise ValueError("missing kernel replay")
    return dict(axioms=axioms, toolchain=pin, version=version.strip())


def audit_lean(output):
    axioms = {}
    for name, names in re.findall(r"'Vox\.(\w+)' depends on axioms: \[([^\]]*)\]", output):
        actual = set(names.split(", "))
        if not actual <= LEAN_AXIOMS:
            raise ValueError(f"unexpected axioms {actual - LEAN_AXIOMS}")
        axioms[name] = sorted(actual)
    if set(axioms) != {"count_ok", "range_ok", "partition"}:
        raise ValueError("incomplete Lean axiom audit: " + output)
    return axioms


def antt(root, source, jobs, claims):
    checkout = Path(os.environ.get("RATTLE", Path.home() / "src/rattle")).resolve()
    lib = subprocess.check_output(["git", "-C", checkout, "archive", RATTLE,
                                   "antt/lib", "antt/third_party"])
    payload = io.BytesIO(lib)
    with tarfile.open(fileobj=payload, mode="a") as archive:
        file = tarfile.TarInfo("src/Lib.antt")
        file.size = len(source)
        archive.addfile(file, io.BytesIO(source))
    (root / "Lib.antt").write_bytes(source)
    container = os.environ.get("ANTT_CONTAINER")
    command = ["docker", "exec", "-i", container, "nice", "-n", "15"] if container else []
    binaries = os.environ.get("ANTT_BIN", str(checkout / "antt/target/release"))
    frontend = os.environ.get("ANTT", binaries + "/antt")
    checker = os.environ.get("ANTT_CORE", binaries + "/antt-core")
    script = (TOOLS / "antt.sh").read_text()
    show = [flag for claim in claims for flag in ("--show", "vox." + claim)]
    output = run([*command, "sh", "-c", script, "vox", frontend, checker, str(jobs), *show],
                 root, payload=payload.getvalue())
    for marker in ["kernel: new", "kernel: proved", "native extensions enabled: none",
                   *(f'"vox.{claim}" :' for claim in claims)]:
        if marker not in output:
            raise ValueError("missing kernel output: " + marker)
    if (output.count("items that took an answer from native code: 0; axioms: none") != len(claims)
            or not output.rstrip().endswith("passed") or "warning:" in output):
        raise ValueError("unexpected AnTT trust report")
    return dict(axioms=[], claims=claims, kernels=["new", "proved"], revision=RATTLE,
                binaries=output.splitlines()[:2], library=digest(lib))


def replay(backend, jobs):
    if jobs < 1:
        raise ValueError("positive worker count required")
    p, build = load()
    source = render(p, backend)
    root = Path(tempfile.mkdtemp(prefix=backend + "-", dir=OUT))
    print("Replay directory:", root, flush=True)
    start = time.monotonic()
    if backend == "lean":
        result = lean(root, source, jobs)
    elif backend == "mailbox":
        capture = json.loads((OUT / "capture.json").read_bytes())
        if capture["buildId"] != build or not capture["mailboxProbe"]:
            raise ValueError("need the linked dispatcher probe from this build")
        result = antt(root, source, jobs, ["counted", "can_report", "drained",
                                          "main_first", "worker_error", "propagated"])
        result["scope"] = "abstract mailbox protocol"
        result["probe"] = capture["mailboxProbe"]
    elif backend in ("slots", "init"):
        capture = json.loads((OUT / "capture.json").read_bytes())
        if capture["buildId"] != build or not capture["slots"] or not capture["slotProbe"]:
            raise ValueError("need the slot fragments and linked probe from this build")
        claims = ["slots_ok", "duplicate", "missing", "leaked"]
        scope = "sequential slot model"
        exploration = None
        if backend == "init":
            if 2 * p["limit"] > p["maximum"]:
                raise ValueError("target lacks room for terminal cursor increments")
            import schedules
            exploration = schedules.check(p)
            print("Schedule exploration", exploration, flush=True)
            claims.extend(["count_ok", "range_ok", "indexed", "disjoint",
                           "cursor_safe", "fresh", "joined", "init_ok"])
            scope = "projected traces of fresh workers with deterministic callbacks"
        result = antt(root, source, jobs, claims)
        result["scope"] = scope
        if exploration:
            result["schedules"] = exploration
    else:
        result = antt(root, source, jobs, ["count_ok", "range_ok"])
    name = "Vox.lean" if backend == "lean" else "Lib.antt"
    checked_source(backend, p, (root / name).read_bytes())
    if load() != (p, build) or render(p, backend) != source:
        raise ValueError("inputs changed during replay")
    result.update(buildId=build, source=digest(source), log=digest((root / "log").read_bytes()),
                  directory=root.name, jobs=jobs, seconds=time.monotonic()-start)
    publish(root / "result.json", result)
    print(backend, "replayed", result.get("claims", []), "axioms", result["axioms"], flush=True)
    return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("backend", choices=["lean", "antt", "slots", "init", "mailbox"])
    parser.add_argument("-j", type=int, default=1)
    options = parser.parse_args()
    replay(options.backend, options.j)
