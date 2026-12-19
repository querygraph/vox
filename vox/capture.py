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

OUT = Path("_build/verified_oxcaml")
SOURCE = Path("lib/parallel.ml")
OBJECT = Path("lib/.leanox_core.objs/native/leanox_core__Parallel")
TOOLS = Path("vox")
CLIENT = TOOLS / "probe.ml"
CLIENT_CMT = TOOLS / ".probe.eobjs/native/dune__exe__Probe.cmt"
FLAGS = {"LEANOX_VOX": "1", "OCAMLPARAM": "_,bin-annot=1"}


def digest(data):
    return hashlib.sha256(data).hexdigest()


def identity(value):
    return digest(json.dumps(value, sort_keys=True, separators=(",", ":")).encode())


def publish(path, value):
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as stream:
        stream.write((json.dumps(value, indent=2, sort_keys=True) + "\n").encode())
    os.replace(stream.name, path)


def inputs():
    paths = [Path("dune-project"), Path("lean-toolchain"), Path("proofs/Scheduler.lean"),
             *(p for p in TOOLS.iterdir() if p.is_file() and
               (p.name == "dune" or p.suffix in {".ml", ".py", ".in", ".sh"})),
             *(TOOLS / "proofs").glob("*.antt"),
             *(p for p in Path("lib").rglob("*") if p.is_file())]
    return {path: path.read_bytes() for path in paths}


def inspect(root, annotation, error=None, *, slots=False):
    exe = root / "_build/default" / TOOLS / "inspect.exe"
    cmd = [exe, root / SOURCE, annotation]
    if slots:
        cmd.extend(["--slots", root / CLIENT, root / "_build/default" / CLIENT_CMT])
    p = subprocess.run(cmd, capture_output=True, text=True)
    if error:
        if p.returncode != 1 or error not in p.stderr:
            raise RuntimeError(f"expected {error!r}, got {p.returncode}: {p.stderr}")
        return p.stderr.strip()
    if p.returncode:
        raise RuntimeError(p.stderr)
    return json.loads(p.stdout)


def build(root, *, tools=False):
    # Dune normally writes only a bytecode .cmt. Require the native sibling
    # produced by this invocation, never a previously cached side output.
    tree = root / "_build/default"
    cmt = (tree / OBJECT).with_suffix(".cmt")
    cmt.unlink(missing_ok=True)
    targets = ["lib/leanox_core.cmxa", "vox/probe.exe"]
    if tools:
        targets.append("vox/inspect.exe")
    subprocess.run(["dune", "build", "--profile=release", "--cache=disabled",
                    "--sandbox=none", *targets], cwd=root, check=True,
                   env={**os.environ, **FLAGS})
    return cmt


def capture(root, cmt, *, slots=False):
    tree = root / "_build/default"
    data = inspect(root, cmt, slots=slots)
    args = data["argv"]
    if (Path(args[0]).name not in ("ocamlopt.opt", "ocamlopt")
            or args[args.index("-o") + 1] != str(OBJECT.with_suffix(".cmx"))
            or "-O3" not in args):
        raise ValueError("expected release native Parallel invocation")
    files = [SOURCE, *(OBJECT.with_suffix(ext) for ext in (".cmt", ".cmx", ".o")),
             Path("lib/.leanox_core.objs/byte/leanox_core__Parallel.cmi"),
             TOOLS / "probe.exe", TOOLS / "inspect.exe"]
    if slots:
        files.extend([CLIENT_CMT, CLIENT_CMT.with_suffix(".o")])
    data["artifacts"] = {str(p): digest((tree / p).read_bytes()) for p in files}
    data["programId"] = identity({key: data[key] for key in
                                  ("unit", "definitions", "intBits", "arrayLimit")})
    return data


def edit(root, before, after, source=SOURCE):
    path = root / source
    text = path.read_text()
    if text.count(before) != 1:
        raise ValueError(f"{source} changed, review mutation: " + before)
    path.write_text(text.replace(before, after))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--model", action="store_true")
    parser.add_argument("--mutations", action="store_true")
    parser.add_argument("--slots", action="store_true")
    parser.add_argument("--mailbox", action="store_true")
    args = parser.parse_args()
    if args.mutations and not args.model:
        parser.error("--mutations needs --model")
    OUT.mkdir(parents=True, exist_ok=True)
    snapshot = inputs()
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        for path, content in snapshot.items():
            (root / path).parent.mkdir(parents=True, exist_ok=True)
            (root / path).write_bytes(content)
        start = time.monotonic()
        cmt = build(root, tools=True)
        data = capture(root, cmt, slots=args.slots)
        elapsed = time.monotonic() - start
        probe = root / "_build/default/vox/probe.exe"
        data["probe"] = json.loads(subprocess.check_output([probe]))
        if args.slots:
            data["slotProbe"] = [json.loads(subprocess.check_output([probe, "--slots", jobs]))
                                 for jobs in ("1", "8")]
        if args.mailbox:
            data["mailboxProbe"] = json.loads(subprocess.check_output(
                [probe, "--mailbox"], timeout=60))
            print("Dispatcher probe", data["mailboxProbe"], flush=True)
        compiler = Path(shutil.which("ocamlopt.opt"))
        data["compiler"] = dict(version=subprocess.check_output(
            [compiler, "-version"], text=True).strip(),
            sha256=digest(compiler.read_bytes()), environment=FLAGS)
        if data["compiler"]["version"] != "5.4.0+ox":
            raise ValueError("unreviewed OxCaml version")
        data["inputs"] = {str(p): digest(b) for p, b in snapshot.items()}
        data["buildId"] = identity(data)

        if args.model:
            import model
            comparison = model.compare(data, probe)

        old = root / "old.cmt"
        shutil.copyfile(cmt, old)
        edit(root, "1 + (n-1)", "2 + (n-1)")
        start = time.monotonic()
        changed = capture(root, build(root))
        rebuild = time.monotonic() - start
        if changed["programId"] == data["programId"]:
            raise ValueError("literal edit has unchanged program identity")
        stale = inspect(root, old, "stale or mismatched source")
        edit(root, "let range ~grain", "let min a _ = a\nlet range ~grain")
        shadow = inspect(root, build(root), "unsupported callee min ")
        if args.mutations:
            import mutations
            comparison["mutations"] = mutations.check(root, snapshot[SOURCE],
                                                      comparison["program"]["maximum"])
        if args.slots:
            import mutations
            slot_tests = mutations.slots(root, snapshot[SOURCE])
        if inputs() != snapshot:
            raise ValueError("inputs changed during capture")
        memory = resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss
        samples = dict(cleanSeconds=elapsed, editSeconds=rebuild,
                       largestChildRSSBytes=memory if platform.system() == "Darwin" else memory*1024,
                       snapshotBytes=sum(map(len, snapshot.values())), annotationBytes=old.stat().st_size)
        data["tests"] = dict(stale=stale, shadow=shadow, editedId=changed["programId"])
        if args.slots:
            data["tests"]["slots"] = slot_tests
        data["measurements"] = samples
        publish(OUT / "capture.json", data)
        if args.model:
            publish(OUT / "model.json", comparison)
            print(comparison["calls"], "compiled calls agree with model and specification")
        for d in data["definitions"]:
            print(d["name"], d["uid"], d["layout"], d["span"])
        print(data["probe"], samples, OUT / "capture.json")


if __name__ == "__main__":
    main()
