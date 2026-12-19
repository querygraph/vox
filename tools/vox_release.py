"""Replay a release at both domain budgets and test the standalone source archive."""
import argparse
import gzip
import io
import json
import os
from pathlib import Path
import subprocess
import tarfile
import tempfile
from zipfile import ZipFile

# Make runs this program with the checkout's vox directory on PYTHONPATH.
from capture import OUT, digest, fingerprint, identity, inputs, publish
from cli import VERSION
import doctor
from evidence import read, worker_budget


def check_project(root, executable, jobs, profile, *, out=None):
    print(f"Checking {profile} at {jobs} job(s)", flush=True)
    env = os.environ.copy()
    if out:
        env["VOX_OUT"] = str(out)

    def run(*args):
        p = subprocess.run([executable, *args, "--json"], cwd=root, env=env, stdout=subprocess.PIPE)
        if p.returncode:
            raise RuntimeError(f"{args[0]} exited {p.returncode}: {p.stdout.decode()}")
        return json.loads(p.stdout)

    report = run("check", "-j", str(jobs))
    if report["profile"] != profile or report != run("verify", report["evidence"]):
        raise ValueError(f"{profile} failed offline verification")
    path = Path(report["directory"])
    manifest = read(path / "manifest.json")
    capture = read(path / "capture.json")
    model = read(path / "model.json")
    slots = capture["slotProbe"]
    capacity = worker_budget(capture, jobs, profile)
    pool = capture["mailboxProbe"]
    if jobs > 1 and not (pool["workers"] > 0 and pool["calls"] > 0):
        raise ValueError("multi-domain release tests require at least two available domains")
    probes = {k: capture[k] for k in ("parallelProbe", "histogramProbe", "probe")}
    probes["slots"] = [{k: sample[k] for k in ("jobs", "cases")} for sample in slots]
    if profile == "vox":
        probes["reader"] = True
    # Program, clients, diagnostics and approved logical results must agree.
    # Build IDs, worker counts, time and per-build logs legitimately differ.
    diagnostics = {k: v for k, v in capture["tests"].items() if k != "editedId"}
    proofs = {}
    for backend, result in report["results"].items():
        if result["jobs"] != jobs:
            raise ValueError(f"wrong {backend} job budget")
        proofs[backend] = {k: result.get(k) for k in
                           ("claims", "statements", "axioms", "source", "policy",
                            "assumptions", "binaries", "negatives", "library", "schedules")}
    observations = dict(inputs=manifest["inputsId"], program=manifest["programId"],
                        calls=model["calls"], counterexamples=model["mutations"],
                        inspector=diagnostics, probes=probes, proofs=proofs)
    return dict(evidence=report["evidence"], jobs=jobs, capacity=capacity, pool=pool,
                observations=identity(observations)), observations


def package(destination, snapshot):
    """Make a deterministic archive of exactly the files the installer owns."""
    stage = OUT / "distribution/aurox"
    contents = {p.name: data for p, data in snapshot.items() if p.parent == Path("aurox")}
    contents["LICENSE"] = Path("LICENSE").read_bytes()
    contents["README.md"] = Path("aurox/README.md").read_bytes()
    with ZipFile(stage / "vox") as z:
        members = {"__main__.py": contents["vox"]}
        members.update({"source/" + p.as_posix(): data for p, data in snapshot.items()})
        if sorted(z.namelist()) != sorted(members) or any(z.read(k) != v for k, v in members.items()):
            raise ValueError("the packaged verifier differs from the checkout")
    contents["vox"] = (stage / "vox").read_bytes()
    prefix = "aurox-" + VERSION
    artifact = destination / (prefix + ".tar.gz")
    with gzip.GzipFile(filename=str(artifact), mode="wb", mtime=0) as stream:
        with tarfile.open(fileobj=stream, mode="w") as tar:
            for name, expected in sorted(contents.items()):
                if (stage / name).read_bytes() != expected:
                    raise ValueError("changed package input " + name)
                entry = tarfile.TarInfo(f"{prefix}/{name}")
                entry.mode = 0o755 if name == "vox" else 0o644
                entry.size = len(expected)
                tar.addfile(entry, io.BytesIO(expected))
    return artifact, prefix


def release(jobs):
    if jobs < 2:
        raise ValueError("the release gate needs one and multiple domains")
    doctor.environment()
    if read(Path("book.build.json"))["version"]["value"] != VERSION:
        raise ValueError("Guide and package versions differ")
    driver = Path("aurox/vox").resolve()
    subprocess.run([driver, "doctor"], check=True)
    source = inputs()
    base = (OUT / "releases").resolve()
    base.mkdir(exist_ok=True, parents=True)
    stage = Path(tempfile.mkdtemp(dir=base, prefix="attempt-"))
    print("Release work directory", stage, flush=True)
    archive, prefix = package(stage, source)
    single, reference = check_project(".", driver, 1, "vox")
    multiple, current = check_project(".", driver, jobs, "vox")
    if reference != current:
        changed = [k for k in current if current[k] != reference[k]]
        raise ValueError(f"domain counts disagree on {changed}")
    with tempfile.TemporaryDirectory(prefix="aurox-client-") as temp:
        # The archive contains our own regular files with the fixed names above.
        with tarfile.open(archive) as tar:
            tar.extractall(temp, **({"filter": "data"} if hasattr(tarfile, "data_filter") else {}))
        project = Path(temp) / prefix
        subprocess.run(["dune", "build", "--root", ".", "-j", str(jobs),
                        "--profile=release", "@runtest", "@install"], cwd=project, check=True)
        client, standalone = check_project(project, project / "vox", jobs, "aurox",
                                            out=stage / "standalone")
    a = standalone["proofs"]["histogram"]["statements"]
    b = reference["proofs"]["applications"]["statements"]
    if not a or not a.items() <= b.items():
        raise ValueError("standalone and project statements differ")
    if source != inputs() or identity(fingerprint(source)) != reference["inputs"]:
        raise ValueError("changed sources during release")
    receipt = dict(version=VERSION, source=reference["inputs"], archive=archive.name,
                   sha256=digest(archive.read_bytes()), full=[single, multiple], standalone=client,
                   claims={name: len(proof["claims"]) for report in (reference, standalone)
                           for name, proof in report["proofs"].items()},
                   calls=reference["calls"], counterexamples=reference["counterexamples"])
    publish(stage / "receipt.json", receipt)
    directory = base / identity(receipt)
    stage.rename(directory)
    publish(base / "latest.json", dict(directory=directory.name, **receipt))
    print("Verified release", directory, flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("-j", required=True, type=int)
    release(parser.parse_args().j)
