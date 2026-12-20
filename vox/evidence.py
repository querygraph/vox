"""Verify the closed set of files produced by a fresh Vox run.

A manifest identifies bytes on a trusted build host. Authenticating a
third party's report requires replay on a host the reviewer controls.
"""
import json
from pathlib import Path
import re

from capture import digest, fingerprint, identity, inputs, publish
from contracts import CONTRACTS, negative_programs
import policy
import recall
import first_checks
import batch
from units import APP_TESTS, check_app_imports
import snapshot
import replay

FORMAT = "vox-evidence-1"
PROFILES = {"vox": ("lean", "applications"), "aurox": ("library",)}


def read(path):
    return json.loads(path.read_bytes())


def inventory(root):
    files = {}
    for p in root.rglob("*"):
        if p.is_symlink():
            raise ValueError("unexpected link in evidence")
        if p.is_file() and p != root / "manifest.json":
            files[str(p.relative_to(root))] = digest(p.read_bytes())
    return files


def directory(root, name):
    if not re.fullmatch("[a-z0-9_-]+", name):
        raise ValueError("invalid evidence directory")
    return root / name


def replay_result(root, backend, program, build, jobs):
    matches = list(root.glob(backend + "-*/result.json"))
    if len(matches) != 1:
        raise ValueError(f"need exactly one {backend} result")
    path, = matches
    d = path.parent
    result = read(path)
    if (result["buildId"] != build or result["directory"] != d.name or result["jobs"] != jobs
            or result["policy"] != digest(policy.LOCK.read_bytes())):
        raise ValueError("replay does not belong to this build")
    log = (d / "log").read_bytes()
    source = (d / ("Vox.lean" if backend == "lean" else "Lib.antt")).read_bytes()
    replay.checked_source(backend, program, source)
    if result["source"] != digest(source) or result["log"] != digest(log):
        raise ValueError("changed replay input or log")
    output = log.decode()
    if backend == "lean":
        claims = policy.LEAN_CLAIMS
        axioms = policy.audit_lean(output)
        statements = policy.exact("lean", claims, policy.lean_statements(output))
        if ("replaying Vox" not in output or policy.LEAN_COMMIT not in output
                or "warning:" in output or "error:" in output
                or result["object"] != digest((d / "Vox.olean").read_bytes())):
            raise ValueError("incomplete Lean replay")
    else:
        contract = CONTRACTS[backend]
        claims = contract.claims
        axioms = []
        mutants = dict(negative_programs(contract, source, program))
        statements, dependencies = policy.audit_antt(output, claims, mutants)
        if (result["dependencyCounts"] != dependencies or result["kernels"] != ["new", "proved"]
                or result["assumptions"] != list(contract.assumptions)
                or result["revision"] != policy.RATTLE or result["negatives"] != list(mutants)):
            raise ValueError("incorrect AnTT policy")
        for claim, expected in mutants.items():
            if (d / f"reject-{claim}.antt").read_bytes() != expected:
                raise ValueError("changed negative example " + claim)
    if (result["claims"] != list(claims) or result["statements"] != statements
            or result["axioms"] != axioms):
        raise ValueError("replay statement or assumption mismatch")
    return d.name


def worker_budget(capture, jobs, profile):
    """Bind the reported worker count to the same executable and job cap."""
    slots = capture["slotProbe"]
    capacity, = {s["capacity"] for s in slots}
    if not 1 <= capacity <= jobs or [s["jobs"] for s in slots] != [1, 8]:
        raise ValueError("unexpected native capacity or initializer cases")
    if not all(s["cases"] > 0 for s in slots):
        raise ValueError("no initializer cases")
    # Six batches per round, each using [0, one, extra, extra, one, extra]
    # workers. A zero-worker run has no worker-failure observations.
    workers = min(7, capacity - 1)
    calls = 16 * (2 * min(workers, 1) + 3 * workers)
    if capture["mailboxProbe"] != dict(workers=workers, calls=calls, batches=96):
        raise ValueError("inconsistent dispatcher probe")
    if profile == "vox" and capture["readerProbe"] != dict(capacity=capacity, passed=True):
        raise ValueError("inconsistent reader probe")
    return capacity


def client_probes(capture, profile):
    """Compare checked client behavior across different native capacities."""
    probes = {k: capture[k] for k in ["probe", *(name + "Probe" for name in APP_TESTS)]}
    # Keep the exact writer and update totals in each run record.
    # Like the reader probe, this one depends on native capacity.
    # Require the complete observation for this run before comparing.
    snapshot.check_evidence(capture)
    probes["snapshotProbe"] = True
    probes["slots"] = [{k: sample[k] for k in ("jobs", "cases")} for sample in capture["slotProbe"]]
    if profile == "vox":
        probes["reader"] = True
        probes["recall"] = capture["recallProbe"]
    return probes


def inspect(root, jobs, profile):
    capture = read(root / "capture.json")
    report = read(root / "model.json")
    program, build = replay.validate(capture, report)
    backends = PROFILES[profile]
    if not all(capture.get(k) for k in CONTRACTS[backends[-1]].requires):
        raise ValueError("missing applications")
    worker_budget(capture, jobs, profile)
    tests = ["slots", "pool", "api", "histogram", "ordered", "first", "snapshot", "batch", "stale", "shadow"]
    if profile == "vox":
        tests.extend(["reader", "recall"])
    if not all(capture["tests"].get(k) for k in tests):
        raise ValueError("missing inspector rejection tests")
    check_app_imports(capture["aurox"])
    batch.check_evidence(capture)
    first_checks.check_evidence(capture)
    snapshot.check_evidence(capture)
    if profile == "vox":
        recall.check_evidence(capture)
    if set(report["mutations"]) != {"overflow", "underflow", "tail", "external"}:
        raise ValueError("missing arithmetic counterexamples")
    if inventory(root / "native") != capture["artifacts"]:
        raise ValueError("incomplete native artifacts")
    if inventory(root / "source") != capture["inputs"]:
        raise ValueError("incomplete input snapshot")
    results = {b: replay_result(root, b, program, build, jobs) for b in backends}
    if read(root / results[backends[-1]] / "result.json")["probe"] != capture["mailboxProbe"]:
        raise ValueError("dispatcher report does not match the native probe")
    return dict(format=FORMAT, profile=profile, buildId=build, inputsId=identity(capture["inputs"]),
                programId=identity(program), policy=digest(policy.LOCK.read_bytes()),
                jobs=jobs, results=results, files=inventory(root))


def commit(out, root, jobs, profile):
    # Every file, including the successful kernel traces and the negative
    # evidence, is complete before the one public reference changes.
    manifest = inspect(root, jobs, profile)
    evidence_id = identity(manifest)
    publish(root / "manifest.json", manifest)
    dest = out / "evidence" / evidence_id
    dest.parent.mkdir(exist_ok=True)
    root.rename(dest)
    pointer = dict(evidence=evidence_id, inputsId=manifest["inputsId"], buildId=manifest["buildId"])
    if identity(fingerprint(inputs())) != pointer["inputsId"]:
        raise ValueError("inputs changed before publication")
    publish(out / "latest.json", pointer)
    return dest


def verify(out, evidence_id=None):
    pointer = None
    if evidence_id is None:
        pointer = read(out / "latest.json")
        evidence_id = pointer["evidence"]
    if not re.fullmatch("[a-f0-9]{64}", evidence_id):
        raise ValueError("invalid evidence ID")
    d = directory(out / "evidence", evidence_id)
    manifest = read(d / "manifest.json")
    if identity(manifest) != evidence_id or manifest["format"] != FORMAT:
        raise ValueError("manifest identity mismatch")
    if pointer and any(pointer[k] != manifest[k] for k in ("inputsId", "buildId")):
        raise ValueError("inconsistent evidence reference")
    if inspect(d, manifest["jobs"], manifest["profile"]) != manifest:
        raise ValueError("files differ from the published evidence")
    return d
