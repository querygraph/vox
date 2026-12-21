"""Capture one isolated release build. Native annotations are Dune side outputs."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import platform
import resource
import shutil
import subprocess
import tempfile
import time

from diagnostics import Issue, typing
from units import (APP_TESTS, CLIENT, CMI_FOLDERS, PARALLEL, RECALL_TEST, STREAM, TYPESEC,
                   capture_app, replace_once)

OUT = Path(os.environ.get("VOX_OUT", "_build/verified_oxcaml"))
SOURCE = PARALLEL.source
TOOLS = Path("vox")
FLAGS = {"LEANOX_VOX": "1", "OCAMLPARAM": "_,bin-annot=1"}


def digest(data):
    return hashlib.sha256(data).hexdigest()


def tool_buffer():
    return memoryview(bytearray(1024 * 1024))


def file_digest(path, buffer=None):
    """One file per hash. Hash only the bytes supplied by this read."""
    if buffer is None:
        buffer = tool_buffer()
    if not buffer:
        raise ValueError("file digest requires a nonempty buffer")
    sha = hashlib.sha256()
    with path.open("rb", buffering=0) as f:
        while size := f.readinto(buffer):
            sha.update(buffer[:size])
    return sha.hexdigest()


def identity(value):
    return digest(json.dumps(value, sort_keys=True, separators=(",", ":")).encode())


def publish(path, value):
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as stream:
        stream.write((json.dumps(value, indent=2, sort_keys=True) + "\n").encode())
    os.replace(stream.name, path)


def inputs(read=Path.read_bytes):
    paths = [Path("dune"), Path("Makefile"), Path("test/reader_test.ml"), Path("dune-project"), Path("lean-toolchain"), Path("proofs/Scheduler.lean"),
             Path("aurox/vox"),
             *(TYPESEC / name for name in
               ("dune", "policy.json", "verified.ml", "recall.ml", "ranked.ml", "queries.ml", "test_recall.ml")),
             *(p for p in TOOLS.iterdir() if p.is_file() and
               (p.name == "dune" or p.suffix in {".ml", ".py", ".in", ".sh", ".json"})),
             *(TOOLS / "proofs").glob("*.antt"),
             *(p for p in Path("lib").rglob("*") if p.is_file())]
    snapshot = {path: read(path) for path in paths}
    # An installed driver can verify an external Aurox package. Its
    # launcher is never an input to the client proof.
    app = Path(os.environ.get("VOX_AUROX", "aurox"))
    for p in app.iterdir():
        if p.is_file() and (p.name in ("dune", "dune-project", "vox.json")
                            or p.suffix in (".ml", ".mli")):
            snapshot[Path("aurox") / p.name] = read(p)
    return snapshot


def input_identity():
    """Compute the driver identity without holding every source file at once.

    Each audit owns its buffer. Use the same path mapping as a fresh
    proof, including the logical names of the installed Aurox files.
    """
    chunk = memoryview(bytearray(256 * 1024))
    hashes = inputs(lambda path: file_digest(path, chunk))
    return identity({str(path): h for path, h in hashes.items()})


def write_snapshot(root, snapshot):
    for path, content in snapshot.items():
        (root / path).parent.mkdir(parents=True, exist_ok=True)
        (root / path).write_bytes(content)


def fingerprint(snapshot):
    return {str(p): digest(b) for p, b in snapshot.items()}


def build(root, *, tools=False, reader=False, library=False, recall=False, quiet=False, extra_targets=()):
    # Dune normally writes only a bytecode .cmt. Require the native sibling
    # produced by this invocation, never a previously cached side output.
    tree = root / "_build/default"
    cmt = tree / PARALLEL.file(".cmt")
    cmt.unlink(missing_ok=True)
    targets = ["lib/leanox_core.cmxa", "vox/probe.exe", *extra_targets]
    if reader:
        targets.append("vox/reader_test.exe")
    if library:
        targets.extend([*APP_TESTS.values(), "aurox/frequencies.exe"])
    if recall:
        targets.append(RECALL_TEST)
    if tools:
        targets.append("vox/inspect.exe")
    build_targets(root, targets, quiet=quiet)
    return cmt


def build_targets(root, targets, *, quiet, flags=FLAGS, jobs=None):
    if jobs is None:
        jobs = os.environ.get("VOX_JOBS")
    budget = ["-j", str(jobs)] if jobs is not None else []
    subprocess.run(["dune", "build", *budget, "--root", ".", "--profile=release", "--cache=disabled",
                    "--sandbox=none", *targets], cwd=root, check=True,
                   env={**os.environ, **flags}, capture_output=quiet, text=quiet)


def capture(root, *, slots=False, pool=False, reader=False, library=False, recall=False):
    tree = root / "_build/default"
    data, files = PARALLEL.capture(root, "worker" if slots else "parallel")
    worker = data.pop("worker")
    data["slots"] = None
    if slots:
        client, artifacts = CLIENT.capture(root, "client")
        data["slots"] = dict(worker=worker, client=client)
        files.extend(artifacts)
    if pool:
        data["pool"] = PARALLEL.inspect(root, "pool")["pool"]
    if reader:
        data["reader"], artifacts = STREAM.capture(root, "stream")
        files.extend([*artifacts, TOOLS / "reader_test.exe"])
    if library:
        data["aurox"], artifacts = capture_app(root, data)
        files.extend(artifacts)
    if recall:
        from recall import capture_recall
        data["recall"], artifacts = capture_recall(root, data["aurox"])
        files.extend(artifacts)
    files.extend([TOOLS / "probe.exe", TOOLS / "inspect.exe"])
    if library:
        # External native clients need Dune's wrapper as well as the
        # individual units. Keep its object for the archive comparison.
        wrapper = Path("aurox/.aurox.objs/native/aurox")
        files.extend([Path("aurox/aurox.a"), Path("aurox/.aurox.objs/byte/aurox.cmi"),
                      wrapper.with_suffix(".cmx"), wrapper.with_suffix(".o")])
    # Keep the project CMIs so that an editor can retype one changed
    # buffer against exactly this build, without rebuilding the library.
    for folder in CMI_FOLDERS:
        files.extend(p.relative_to(tree) for p in (tree / folder / "byte").glob("*.cmi"))
    data["artifacts"] = {str(p): digest((tree / p).read_bytes()) for p in set(files)}
    data["programId"] = identity({key: data[key] for key in
                                  ("unit", "definitions", "intBits", "arrayLimit")})
    return data


def edit(root, before, after):
    path = root / SOURCE
    path.write_text(replace_once(SOURCE, path.read_text(), before, after))


def keep_artifacts(root, data):
    # Archive only the original build. The following rejection tests
    # deliberately invalidate its Dune tree.
    dest = OUT / "native"
    dest.mkdir()
    for name, expected in data["artifacts"].items():
        path = dest / name
        path.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy(root / "_build/default" / name, path)
        if digest(path.read_bytes()) != expected:
            raise ValueError(f"artifact changed before archival: {name}")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--keep-artifacts", action="store_true")
    parser.add_argument("--model", action="store_true")
    parser.add_argument("--mutations", action="store_true")
    parser.add_argument("--slots", action="store_true")
    parser.add_argument("--mailbox", action="store_true")
    parser.add_argument("--pool", action="store_true")
    parser.add_argument("--reader", action="store_true")
    parser.add_argument("--library", "--histogram", action="store_true")
    parser.add_argument("--recall", action="store_true")
    args = parser.parse_args()
    if args.recall:
        args.library = True
    if args.reader or args.library:
        args.pool = True
    if args.pool:
        args.mailbox = args.slots = True
    if args.mutations and not args.model:
        parser.error("--mutations needs --model")
    OUT.mkdir(parents=True, exist_ok=True)
    snapshot = inputs()
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        write_snapshot(root, snapshot)
        start = time.monotonic()
        try:
            cmt = build(root, tools=True, reader=args.reader, library=args.library,
                        recall=args.recall, quiet=True)
        except subprocess.CalledProcessError as e:
            raise typing(SOURCE, e.stderr or e.stdout) from None
        data = capture(root, slots=args.slots, pool=args.pool, reader=args.reader,
                       library=args.library, recall=args.recall)
        elapsed = time.monotonic() - start
        probe = root / "_build/default/vox/probe.exe"
        if args.model:
            import model
            error = model.counterexample(data, probe)
            if error:
                raise error
        data["probe"] = json.loads(subprocess.check_output([probe]))
        if args.slots:
            data["slotProbe"] = [json.loads(subprocess.check_output([probe, "--slots", jobs]))
                                 for jobs in ("1", "8")]
        if args.mailbox:
            data["mailboxProbe"] = json.loads(subprocess.check_output(
                [probe, "--mailbox"], timeout=60))
            print("Dispatcher probe", data["mailboxProbe"], flush=True)
        if args.reader:
            subprocess.run([probe.with_name("reader_test.exe")], check=True, timeout=120)
            data["readerProbe"] = {"passed": True, "capacity": data["slotProbe"][0]["capacity"]}
            print("Reader suite passed", flush=True)
        if args.library:
            clients = {**APP_TESTS, **({"recall": RECALL_TEST} if args.recall else {})}
            for test, executable in clients.items():
                app = root / "_build/default" / executable
                tests = subprocess.check_output([app], text=True, timeout=120).strip()
                print(tests, flush=True)
                data[test + "Probe"] = tests
        compiler = Path(shutil.which("ocamlopt.opt"))
        data["compiler"] = dict(version=subprocess.check_output(
            [compiler, "-version"], text=True).strip(),
            sha256=digest(compiler.read_bytes()), environment=FLAGS,
            config=digest(subprocess.check_output([compiler, "-config"])),
            dune=subprocess.check_output(["dune", "--version"], text=True).strip(),
            duneSHA256=digest(Path(shutil.which("dune")).read_bytes()),
            target=dict(system=platform.system(), machine=platform.machine()))
        if data["compiler"]["version"] != "5.4.0+ox":
            raise ValueError("unreviewed OxCaml version")
        data["inputs"] = fingerprint(snapshot)
        if args.keep_artifacts:
            keep_artifacts(root, data)
        data["buildId"] = identity(data)

        if args.model:
            comparison = model.compare(data, probe)

        start = time.monotonic()
        shadow = PARALLEL.reject(root, "parallel", data,
                                 [("let range ~grain", "let min a _ = a\nlet range ~grain")],
                                 "unsupported callee min ")
        if args.slots:
            import mutations
            slot_tests = mutations.slots(root, data)
        if args.mutations:
            import mutations
            denied = mutations.external(root, data)
        if args.pool:
            pool_tests = mutations.pool(root, data)
        if args.reader:
            reader_tests = mutations.reader(root, data)
        if args.library:
            api_tests = mutations.public_api(root)
            app_tests = mutations.histogram(root, data)
            ordered_tests = mutations.ordered(root, data)
            import snapshot as publication
            snapshot_tests = publication.rejections(root, data["aurox"])
            import batch
            batch_tests = batch.rejections(root, data["aurox"]["first"])
            import first_checks
            first_tests = first_checks.rejections(root, data["aurox"]["first"])
        if args.recall:
            from recall import rejections
            recall_tests = rejections(root, data["recall"])
        retyped = time.monotonic() - start
        old = root / "old.cmt"
        shutil.copyfile(cmt, old)
        edit(root, "1 + (n-1)", "2 + (n-1)")
        start = time.monotonic()
        build(root)
        changed = capture(root)
        rebuild = time.monotonic() - start
        if changed["programId"] == data["programId"]:
            raise ValueError("literal edit has unchanged program identity")
        stale = PARALLEL.inspect(root, "parallel", annotation=old, error="stale or mismatched source")
        if args.mutations:
            comparison["mutations"] = mutations.check(root, snapshot[SOURCE],
                                                      comparison["program"]["maximum"])
            comparison["mutations"]["external"] = denied
        if inputs() != snapshot:
            raise ValueError("inputs changed during capture")
        memory = resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss
        samples = dict(cleanSeconds=elapsed, editSeconds=rebuild, rejectionSeconds=retyped,
                       largestChildRSSBytes=memory if platform.system() == "Darwin" else memory*1024,
                       snapshotBytes=sum(map(len, snapshot.values())), annotationBytes=old.stat().st_size)
        data["tests"] = dict(stale=stale, shadow=shadow, editedId=changed["programId"])
        if args.slots:
            data["tests"]["slots"] = slot_tests
        if args.pool:
            data["tests"]["pool"] = pool_tests
        if args.reader:
            data["tests"]["reader"] = reader_tests
        if args.library:
            data["tests"]["api"] = api_tests
            data["tests"]["histogram"] = app_tests
            data["tests"]["ordered"] = ordered_tests
            data["tests"]["first"] = first_tests
            data["tests"]["snapshot"] = snapshot_tests
            data["tests"]["batch"] = batch_tests
        if args.recall:
            data["tests"]["recall"] = recall_tests
        data["measurements"] = samples
        publish(OUT / "capture.json", data)
        if args.model:
            publish(OUT / "model.json", comparison)
            print(comparison["calls"], "compiled calls agree with model and specification")
        for d in data["definitions"]:
            print(d["name"], d["uid"], d["layout"], d["span"])
        print(data["probe"], samples, OUT / "capture.json")


if __name__ == "__main__":
    try:
        main()
    except Issue as problem:
        publish(OUT / "issue.json", problem.record())
        raise SystemExit(str(problem))
