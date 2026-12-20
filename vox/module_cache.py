"""Content-addressed local builds. Only completed and audited results are reusable."""
import errno
import json
import os
from pathlib import Path
import tempfile

import author
import capture
import module_project
import module_tools
import policy


def inputs(project, budget, jobs):
    return dict(format="vox-build-1", module=project.file.name,
                using=project.provider.name if project.provider else None, cases=budget,
                sources=capture.fingerprint(project.sources()),
                driver=capture.identity(capture.fingerprint(capture.inputs())),
                policy=capture.identity(policy.reviewed()), rattle=policy.RATTLE,
                toolchain=module_tools.identity(jobs))


def consistent(proof, key, path):
    toolchain = key["toolchain"]
    if (any(key[name] != proof[name] for name in ("sources", "driver", "rattle"))
            or any(toolchain[name] != proof[name] for name in ("library", "binaries"))
            or json.loads((path / "native.json").read_bytes())["compiler"]["sha256"]
            != toolchain["tools"]["ocamlopt.opt"]):
        raise ValueError("module proof and build inputs disagree")


def publish(project, key, dest, jobs):
    """A competing successful build may win the rename. Audit its full result too."""
    with tempfile.TemporaryDirectory(dir=dest.parent, prefix=".vox-") as temp:
        stage = Path(temp) / "entry"
        proof = stage / "proof"
        author.prove(project.file, proof, jobs, budget=key["cases"], provider=project.provider)
        if inputs(project, key["cases"], jobs) != key:
            raise ValueError("build tools or inputs changed while proving")
        result = author.verify_module(project.file, proof, project.provider)
        consistent(result, key, proof)
        # The directory is part of the local verdict. Give it its final
        # location while the whole entry is still private to this process.
        result["directory"] = str(dest / "proof")
        capture.publish(proof / "result.json", result)
        capture.publish(stage / "inputs.json", key)
        try:
            os.rename(stage, dest)
        except OSError as exc:
            if exc.errno not in (errno.EEXIST, errno.ENOTEMPTY):
                raise
            return False
        return True


def build(file, provider, root, budget, jobs):
    if jobs < 1:
        raise ValueError("expected positive jobs")
    project = module_project.Project(file, provider)
    key = inputs(project, budget, jobs)
    name = capture.identity(key)
    root.mkdir(parents=True, exist_ok=True)
    dest = root.resolve() / name
    fresh = False
    if not dest.exists() and not dest.is_symlink():
        fresh = publish(project, key, dest, jobs)
    proof = dest / "proof"
    receipt = dest / "inputs.json"
    if (any(p.is_symlink() for p in (dest, proof, receipt))
            or not receipt.is_file() or not proof.is_dir()
            or json.loads(receipt.read_bytes()) != key):
        raise ValueError("changed build record or incomplete local build")
    result = author.verify_module(file, proof, provider)
    consistent(result, key, proof)
    if capture.fingerprint(project.sources()) != key["sources"]:
        raise ValueError("source changed during local verification")
    return dict(directory=str(proof), key=name, reused=not fresh, claims=result["claims"])
