"""Installed build rule. Reuse, provenance, failed edits and race checks."""
from concurrent.futures import ThreadPoolExecutor
import os
from pathlib import Path
import shlex
import shutil
import subprocess


def exercise(project):
    root = project.root
    project.reset()
    sources = ("circuit.ml", "--using", "polarity.ml")
    store = root / "_build" / "vox"

    def build(*args, status=0):
        return project.vox("build", *sources, "-j", project.jobs, *args, status=status)

    def reject(name, code):
        before = set(store.iterdir())
        result = build(status=1)
        fault = result.get("diagnostics", [result])[0]
        if fault.get("code") != code or set(store.iterdir()) != before:
            raise ValueError(f"{name} should have left no new build: {result}")

    def changed(name, path, content, *, mode=None):
        old = path.stat() if path.exists() else None
        path.write_text(content)
        if mode:
            path.chmod(mode)
        if old:
            os.utime(path, ns=(old.st_atime_ns, old.st_mtime_ns))
        value = build()
        if value["reused"] or value["key"] == initial["key"]:
            raise ValueError(f"reused earlier output with a changed {name}")
        project.verify(value["directory"])
        return value

    initial = build()
    if initial["reused"]:
        raise ValueError("reused an empty build")
    proof = Path(initial["directory"])
    receipt = proof / "result.json"
    written = receipt.stat().st_mtime_ns
    (root / "circuit.ml").touch()
    if (build() != dict(initial, reused=True) or receipt.stat().st_mtime_ns != written
            or project.verify(str(proof))["claims"] != initial["claims"]):
        raise ValueError("expected reuse after a timestamp-only edit")
    for item in (proof / "polarity.cmx", proof / "Proof.antt", proof.parent / "inputs.json"):
        old = item.read_bytes()
        try:
            item.write_bytes(old + b"x")
            reject(item.name, "V301")
        finally:
            item.write_bytes(old)
    print("Reused an intact build and rejected edits to objects, proofs and the build record.", flush=True)

    source = root / "polarity.ml"
    changed("implementation", source, "let convert (b : bool) = b\n")
    source.write_text("let convert (_ : bool) = false\n")
    reject("constant adapter", "V302")
    project.reset()
    api = root / "circuit.mli"
    changed("signature", api, api.read_text() + "\n")
    project.reset()
    proof_file = root / "circuit.antt"
    changed("theorem", proof_file, proof_file.read_text().replace("cancel", "twice"))
    project.reset()

    # Two executables at the very same path have the same size and
    # timestamps. One of them cannot prove a build made by the other.
    # The installed module path builds its reader directly with ocamlc.
    original = shutil.which("ocamlc.opt", path=project.env["PATH"])
    compiler = root / "ocamlc.opt"
    script = "#!/bin/sh\n# revision %s\nexec " + shlex.quote(original) + " \"$@\"\n"
    try:
        left = changed("tool", compiler, script % "A", mode=0o755)
        right = changed("tool", compiler, script % "B", mode=0o755)
        if left["key"] == right["key"]:
            raise ValueError("tool drift under a stable path")
    finally:
        compiler.unlink(missing_ok=True)
    if build() != dict(initial, reused=True):
        raise ValueError("failed to recover the original proof after restoring all inputs")
    print("Rebuilt for implementation, signature, theorem and same-path tool edits.", flush=True)

    with ThreadPoolExecutor(max_workers=2) as pool:
        pair = list(pool.map(lambda _: build("--out", "concurrent"), range(2)))
    if (sum(p["reused"] for p in pair) != 1 or pair[0]["directory"] != pair[1]["directory"]
            or pair[0]["key"] != initial["key"]):
        raise ValueError("simultaneous compilers did not agree on one valid result")
    project.verify(pair[0]["directory"])
    print("Simultaneous builds delivered one complete checked project.", flush=True)


def rule(project):
    shutil.copyfile(Path(__file__).with_name("Makefile"), project.root / "Makefile")
    # The strict findlib configuration contains only the standard library
    # and Aurox. Expose the proof reader's build packages to this combined
    # build-and-link command, with the isolated prefix first for Aurox.
    package = Path(subprocess.check_output(["ocamlfind", "query", "aurox"], text=True).strip())
    env = dict(project.env, OCAMLPATH=str(package.parent))
    selected = subprocess.check_output(["ocamlfind", "query", "aurox"], text=True, env=env)
    if not Path(selected.strip()).samefile(package):
        raise ValueError("standalone build rule would use the wrong installation")
    result = subprocess.run(["make", "run", f"JOBS={project.jobs}"], cwd=project.root,
                            capture_output=True, text=True, env=env)
    if result.returncode or "false becomes true, 8190 round trips passed" not in result.stdout:
        raise ValueError(f"standalone build rule failed: {result.stdout} {result.stderr}")
    print("Standalone make run linked the checked pair and passed 8190 round trips.", flush=True)
