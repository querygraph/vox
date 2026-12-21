"""Instantiate reviewed proof templates with captured constructor data."""
import argparse
import io
import json
import os
from pathlib import Path
import subprocess
import sys
import tarfile
import tempfile
import time

from capture import OUT, TOOLS, identity, inputs, fingerprint, digest, publish
from model import program
from contracts import CONTRACTS, negative_programs, ranges
import diagnostics
import policy
import portable
import first
import batch
import queries
import ranked
import snapshot
import operands
import tables
from policy import RATTLE, audit_lean


def validate(capture, report):
    policy.reviewed()
    build = {k: v for k, v in capture.items() if k not in ("buildId", "tests", "measurements")}
    if identity(build) != report["buildId"] or report["buildId"] != capture["buildId"]:
        raise ValueError("capture and model have different build identities")
    if capture["inputs"] != fingerprint(inputs()):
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
    contract = ranges if backend == "ranges" else CONTRACTS.get(backend)
    if contract and contract.fragments:
        # Each proof fragment starts with one import paragraph. AnTT
        # requires all imports before the first declaration in a module.
        imports, bodies = [], []
        for name in contract.fragments:
            header, _, body = (TOOLS / f"proofs/{name}.antt").read_text().partition("\n\n")
            imports.append(header)
            bodies.append(body)
        text = "\n".join([*imports, render(p, "antt").decode(), *bodies])
        for key, ops in p["protocols"].items():
            slot = "@" + key.upper() + "@"
            text = text.replace(slot, " ∷ ".join([*ops, "[]"]))
        for rule in (first.RULE, ranked.RULE, snapshot.RULE, batch.RULE, queries.RULE):
            if rule.fragment in contract.fragments:
                for slot, value in rule.equations(p[rule.fragment.lower()]):
                    if text.count(slot) != 1:
                        raise ValueError("unexpected operand slot " + slot)
                    text = text.replace(slot, value)
        if "Policy" in contract.fragments:
            for slot, equations in (*tables.equations(p["tables"]), *operands.equations(p["operands"])):
                if text.count(slot) != 1:
                    raise ValueError("unexpected policy slot " + slot)
                text = text.replace(slot, equations)
        if "@" in text:
            raise ValueError("incomplete captured protocol for " + backend)
        return text.encode()
    template = (TOOLS / f"check.{backend}.in").read_text()
    if backend == "lean":
        template = Path("proofs/Scheduler.lean").read_text() + template
    for name, slot in [("chunks", "@COUNT@"), ("range", "@RANGE@")]:
        if template.count(slot) != 1:
            raise ValueError("missing or ambiguous slot " + slot)
        template = template.replace(slot, term(p[name], backend))
    return template.encode()


def checked_source(backend, p, source):
    policy.reviewed()
    if render(p, backend) != source:
        raise ValueError("program or contract mismatch")


def run(command, root, *, env=None, payload=None):
    result = subprocess.run(command, input=payload, cwd=root, env=env,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    with (root / "log").open("ab") as log:
        log.write(result.stdout)
    if result.returncode:
        output = result.stdout.decode(errors="replace")
        issue = diagnostics.proof(root, output)
        if issue:
            raise issue
        raise RuntimeError(output[-3000:])
    return result.stdout.decode()


def lean(root, source, jobs):
    pin = Path("lean-toolchain").read_text().strip()
    env = dict(os.environ, ELAN_TOOLCHAIN=pin, LEAN_PATH=str(root.resolve()))
    version = run(["lean", "--version"], root, env=env)
    if policy.LEAN_COMMIT not in version:
        raise ValueError("unreviewed Lean version " + version)
    prefix = Path(subprocess.check_output(["lean", "--print-prefix"], cwd=root,
                                          text=True, env=env).strip())
    binaries = {name: digest((prefix / "bin" / name).read_bytes())
                for name in ("lean", "leanchecker")}
    (root / "Vox.lean").write_bytes(source)
    output = run(["lean", "-j", str(jobs), "-o", "Vox.olean", "Vox.lean"], root, env=env)
    if "warning:" in output:
        raise ValueError(output)
    axioms = audit_lean(output)
    statements = policy.exact("lean", policy.LEAN_CLAIMS, policy.lean_statements(output))
    replay = run(["leanchecker", "-v", "Vox"], root, env=env)
    if "replaying Vox" not in replay:
        raise ValueError("missing kernel replay")
    return dict(axioms=axioms, toolchain=pin, version=version.strip(), binaries=binaries,
                statements=statements, claims=policy.LEAN_CLAIMS, kernel="leanchecker",
                object=digest((root / "Vox.olean").read_bytes()))


def antt_tools():
    if portable.active():
        return None, portable.command(), *portable.BINARIES
    checkout = Path(os.environ.get("RATTLE", Path.home() / "src/rattle")).resolve()
    container = os.environ.get("ANTT_CONTAINER")
    docker = os.environ.get("ANTT_DOCKER", "docker")
    command = [docker, "exec", "-i", container, "nice", "-n", "15"] if container else []
    # Only an explicit user environment can opt in to an SSH prover.
    # Never enable a remote destination from a project's tools.json.
    if host := os.environ.get("ANTT_SSH"):
        command = [sys.executable, "-I", str(Path(__file__).with_name("ssh_runner.py")), host, *command]
    binaries = os.environ.get("ANTT_BIN", str(checkout / "antt/target/release"))
    frontend = os.environ.get("ANTT", binaries + "/antt")
    checker = os.environ.get("ANTT_CORE", binaries + "/antt-core")
    return checkout, command, frontend, checker


def bundle(checkout, files):
    """Archive the standard library from Git with the exact experiment inputs."""
    if checkout is None:
        lib = portable.library()
    else:
        lib = subprocess.check_output(["git", "-C", checkout, "archive", RATTLE,
                                       "antt/lib", "antt/third_party"])
    payload = io.BytesIO(lib)
    with tarfile.open(fileobj=payload, mode="a") as archive:
        for path, content in files.items():
            file = tarfile.TarInfo(path)
            file.size = len(content)
            archive.addfile(file, io.BytesIO(content))
    return payload.getvalue(), digest(lib)


def kernel_run(root, source, jobs, claims, negatives, *, modules=None):
    checkout, command, frontend, checker = antt_tools()
    files = {"src/Lib.antt": source}
    if modules is not None:
        if modules["Lib.antt"] != source:
            raise ValueError("changed root module")
        for name, text in modules.items():
            if name == "Lib.antt":
                continue
            files["src/" + name] = text
            path = root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(text)
    if "projected_reason" in negatives:
        files["reject/decisions"] = ("\n".join(operands.core_changes()) + "\n").encode()
    for claim, bad in negatives.items():
        files[f"reject/{claim}.antt"] = bad
        (root / f"reject-{claim}.antt").write_bytes(bad)
    payload, library = bundle(checkout, files)
    (root / "Lib.antt").write_bytes(source)
    script = (TOOLS / "antt.sh").read_text()
    show = [flag for claim in claims for flag in ("--show", "vox." + claim)]
    output = run([*command, "sh", "-c", script, "vox", frontend, checker, str(jobs), *show],
                 root, payload=payload)
    if checkout is None and (output.splitlines()[:2], library) != portable.identity():
        raise ValueError("AnTT replay differs from the bundled tools")
    return output, library


def antt(root, source, jobs, contract, program):
    claims = contract.claims
    negatives = dict(negative_programs(contract, source, program))
    output, library = kernel_run(root, source, jobs, claims, negatives)
    statements, closure = policy.audit_antt(output, claims, negatives)
    return dict(axioms=[], claims=claims, kernels=["new", "proved"], revision=RATTLE,
                scope=contract.scope, assumptions=contract.assumptions, negatives=list(negatives),
                statements=statements, dependencyCounts=closure,
                binaries=output.splitlines()[:2], library=library)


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
    else:
        contract = CONTRACTS[backend]
        capture = json.loads((OUT / "capture.json").read_bytes())
        if capture["buildId"] != build or not all(capture.get(key) for key in contract.requires):
            raise ValueError(f"need {contract.requires} from this build")
        exploration = None
        if "Schedule" in contract.fragments:
            if 2 * p["limit"] > p["maximum"]:
                raise ValueError("target lacks room for terminal cursor increments")
            import schedules
            exploration = schedules.check(p)
            print("Schedule exploration", exploration, flush=True)
        if "Histogram" in contract.fragments and p["limit"] < 256:
            raise ValueError("target cannot allocate 256 histogram bins")
        result = antt(root, source, jobs, contract, p)
        if "mailboxProbe" in contract.requires:
            result["probe"] = capture["mailboxProbe"]
        if exploration:
            result["schedules"] = exploration
    name = "Vox.lean" if backend == "lean" else "Lib.antt"
    checked_source(backend, p, (root / name).read_bytes())
    if load() != (p, build) or render(p, backend) != source:
        raise ValueError("inputs changed during replay")
    result.update(buildId=build, policy=digest(policy.LOCK.read_bytes()), source=digest(source), log=digest((root / "log").read_bytes()),
                  directory=root.name, jobs=jobs, seconds=time.monotonic()-start)
    publish(root / "result.json", result)
    print(backend, "replayed", len(result["claims"]), "claims. Axioms", result["axioms"], flush=True)
    return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("backend", choices=["lean", *CONTRACTS])
    parser.add_argument("-j", type=int, default=1)
    options = parser.parse_args()
    try:
        replay(options.backend, options.j)
    except diagnostics.Issue as problem:
        publish(OUT / "issue.json", problem.record())
        raise SystemExit(str(problem))
