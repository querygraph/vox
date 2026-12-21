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
from contracts import CONTRACTS, negative_programs
import doctor
from evidence import client_probes, read, worker_budget
import replay
import vox_editor_check
import vox_vsix


def write_archive(destination, prefix, files, *, executable=None):
    artifact = destination / (prefix + ".tar.gz")
    # Python 3.13 and 3.15 use different default gzip levels. Fix both
    # the level and the timestamp so that all release hosts agree.
    with gzip.GzipFile(filename=str(artifact), mode="wb", mtime=0, compresslevel=6) as stream:
        with tarfile.open(fileobj=stream, mode="w") as tar:
            for name, data in sorted(files.items()):
                if Path(name).is_absolute() or ".." in Path(name).parts:
                    raise ValueError("unexpected archive path")
                entry = tarfile.TarInfo(f"{prefix}/{name}")
                entry.mode = 0o755 if name == executable else 0o644
                entry.size = len(data)
                tar.addfile(entry, io.BytesIO(data))
    return artifact


def proof_files(root, manifest, model):
    """Only reviewed mathematical inputs and statements travel in this archive."""
    def encode(value):
        return (json.dumps(value, sort_keys=True, indent=2, ensure_ascii=False) + "\n").encode()

    profile = manifest["profile"]
    program = model["program"]
    if identity(program) != manifest["programId"]:
        raise ValueError("proof archive has a different program")
    files = {f"{profile}/program.json": encode(program)}
    for backend, folder in manifest["results"].items():
        source = "Vox.lean" if backend == "lean" else "Lib.antt"
        directory = root / folder
        result = read(directory / "result.json")
        data = (directory / source).read_bytes()
        if digest(data) != result["source"]:
            raise ValueError(f"changed {backend} proof source")
        replay.checked_source(backend, program, data)
        base = f"{profile}/{backend}"
        files[f"{base}/{source}"] = data
        public = {k: result[k] for k in ("source", "statements", "axioms", "policy",
                  "scope", "assumptions", "kernels", "revision", "toolchain", "dependencyCounts",
                  "negatives") if k in result}
        files[f"{base}/claims.json"] = encode(public)
        if backend != "lean":
            for claim, bad in negative_programs(CONTRACTS[backend], data, program):
                if (directory / f"reject-{claim}.antt").read_bytes() != bad:
                    raise ValueError(f"changed negative example for {claim}")
                files[f"{base}/reject/{claim}.antt"] = bad
    return files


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
    capacity = worker_budget(capture, jobs, profile)
    pool = capture["mailboxProbe"]
    if jobs > 1 and not (pool["workers"] > 0 and pool["calls"] > 0):
        raise ValueError("multi-domain release tests require at least two available domains")
    probes = client_probes(capture, profile)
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
    record = dict(evidence=report["evidence"], jobs=jobs, capacity=capacity, pool=pool,
                  snapshot=capture["snapshotProbe"], observations=identity(observations))
    return record, observations, proof_files(path, manifest, model)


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
    for name, expected in contents.items():
        if (stage / name).read_bytes() != expected:
            raise ValueError("changed package input " + name)
    return write_archive(destination, prefix, contents, executable="vox"), prefix


def editor_package(stage):
    """Bind the downloadable extension to the same command as the Aurox archive."""
    filename = vox_vsix.filename()
    target = stage / filename
    target.write_bytes((vox_vsix.OUTPUT / filename).read_bytes())
    driver = OUT / "distribution/aurox/vox"
    times = vox_editor_check.test_package(target, driver)
    # Wall-clock times vary by release host. Keep them outside the portable facts.
    publish(stage / "editor-times.json", times)
    print("VS Code selected proof times (s)", times, flush=True)
    return dict(archive=filename, sha256=digest(target.read_bytes()),
                driver=digest(driver.read_bytes()))


def portable_files(stage):
    """Stage the exact offline image and the matching Debian source packages."""
    details = []
    for name in (vox_vsix.IMAGE, vox_vsix.SOURCES):
        data = vox_vsix.payload(name)
        (stage / name).write_bytes(data)
        details.append(dict(archive=name, sha256=digest(data)))
    return details


def assets(receipt):
    return [receipt, receipt["proofs"], receipt["editor"], *receipt["checker"]]


def check_downloads(reference, local):
    """Compare portable facts and archive bytes. Never unpack downloaded code."""
    published = read(reference / "receipt.json")
    # The full and standalone run records include host-specific evidence.
    for key in ("version", "source", "calls", "claims", "counterexamples",
                "archive", "sha256", "proofs", "editor", "checker"):
        if published.get(key) != local[key]:
            raise ValueError(f"release receipt disagrees on {key}")
    for details in assets(local):
        # File names and expected hashes come from our fresh build.
        path = reference / details["archive"]
        if digest(path.read_bytes()) != details["sha256"]:
            raise ValueError(f"download differs from local build: {path.name}")
        print("Reproduced", path.name, details["sha256"], flush=True)


def release(jobs, against=None):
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
    checker = portable_files(stage)
    editor = editor_package(stage)
    single, reference, first = check_project(".", driver, 1, "vox")
    multiple, current, full = check_project(".", driver, jobs, "vox")
    if first != full:
        raise ValueError("domain budgets produced different proof files")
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
        client, standalone, subset = check_project(project, project / "vox", jobs, "aurox",
                                                   out=stage / "standalone")
    a = standalone["proofs"]["library"]["statements"]
    b = reference["proofs"]["applications"]["statements"]
    if not a or not a.items() <= b.items():
        raise ValueError("standalone and project statements differ")
    if source != inputs() or identity(fingerprint(source)) != reference["inputs"]:
        raise ValueError("changed sources during release")
    proofs = write_archive(stage, f"vox-{VERSION}-proofs", full | subset)
    with ZipFile(stage / editor["archive"]) as vsix:
        vox_vsix.check(vsix, OUT / "distribution/aurox/vox")
    if digest((stage / editor["archive"]).read_bytes()) != editor["sha256"]:
        raise ValueError("changed VSIX during release")
    if any(digest((stage / item["archive"]).read_bytes()) != item["sha256"] for item in checker):
        raise ValueError("changed checker files during release")
    receipt = dict(version=VERSION, source=reference["inputs"], archive=archive.name,
                   editor=editor, checker=checker,
                   proofs=dict(archive=proofs.name, sha256=digest(proofs.read_bytes())),
                   sha256=digest(archive.read_bytes()), full=[single, multiple], standalone=client,
                   claims={name: len(proof["claims"]) for report in (reference, standalone)
                           for name, proof in report["proofs"].items()},
                   calls=reference["calls"], counterexamples=reference["counterexamples"])
    if against is not None:
        check_downloads(against, receipt)
    publish(stage / "receipt.json", receipt)
    directory = base / identity(receipt)
    stage.rename(directory)
    publish(base / "latest.json", dict(directory=directory.name, **receipt))
    print("Verified release", directory, flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("-j", required=True, type=int)
    parser.add_argument("--against", type=Path, default=os.getenv("VOX_COMPARE_RELEASE"),
                        help="compare fresh archives with a directory of release downloads")
    args = parser.parse_args()
    release(args.j, args.against)
