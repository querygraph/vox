"""Content-addressed local builds. Only completed and audited results are reusable."""
from dataclasses import dataclass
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
import replay_store


def driver():
    return dict(driver=capture.input_identity(),
                policy=capture.identity(policy.reviewed()), rattle=policy.RATTLE)


def key_for(project, budget, sources, environment):
    scope = {"only": project.only} if project.only is not None else {}
    if project.offered:
        scope["offered"] = True
    using = {p.file.name: [lib.file.name for lib in p.uses] for p in (*project.closure, project) if p.uses}
    return dict(format="vox-build-2", module=project.file.name, **scope, using=using, cases=budget,
                sources=sources, **environment)


def inputs(project, budget, jobs):
    return key_for(project, budget, capture.fingerprint(project.sources()),
                   dict(**driver(), toolchain=module_tools.identity(jobs)))


def consistent(proof, key, path):
    toolchain = key["toolchain"]
    if (any(key[name] != proof[name] for name in ("sources", "driver", "rattle"))
            or any(toolchain[name] != proof[name] for name in ("library", "binaries"))
            or json.loads((path / "native.json").read_bytes())["compiler"]["sha256"]
            != toolchain["tools"]["ocamlopt.opt"]):
        raise ValueError("module proof and build inputs disagree")


def publish(project, key, dest, jobs, shared, progress, attempt):
    """A competing successful build may win the rename. Audit its full result too."""
    with tempfile.TemporaryDirectory(dir=dest.parent, prefix=".vox-") as temp:
        stage = Path(temp) / "entry"
        proof = stage / "proof"
        author.prove(project, proof, jobs, budget=key["cases"],
                     shared=shared, progress=progress, attempt=attempt)
        if inputs(project, key["cases"], jobs) != key:
            raise ValueError("build tools or inputs changed while proving")
        result = author.verify_module(project, proof)
        consistent(result, key, proof)
        attempt.commit()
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


def receipt(dest):
    proof = dest / "proof"
    path = dest / "inputs.json"
    if (any(p.is_symlink() for p in (dest, proof, path))
            or not path.is_file() or not proof.is_dir()):
        raise ValueError("changed build record or incomplete local build")
    record = json.loads(path.read_bytes())
    if not isinstance(record, dict) or capture.identity(record) != dest.name:
        raise ValueError("changed build record or incomplete local build")
    return record


def audit(project, dest, key):
    if receipt(dest) != key:
        raise ValueError("different build inputs")
    proof = dest / "proof"
    result = author.verify_module(project, proof)
    consistent(result, key, proof)
    if capture.fingerprint(project.sources()) != key["sources"]:
        raise ValueError("source changed during local verification")
    return result


@dataclass
class Checked:
    project: module_project.Project
    key: dict
    proof: dict
    fresh: bool = False
    # The build whose kernel run this one shares, if any.
    source: str | None = None


def obtain(project, root, key, jobs, *, shared=None, progress=None):
    dest = root / capture.identity(key)
    attempt = replay_store.Attempt(root, key)
    fresh = False
    if not dest.exists() and not dest.is_symlink():
        fresh = publish(project, key, dest, jobs, shared, progress, attempt)
    if progress:
        progress("audit")
    source = attempt.prior.origin if fresh and attempt.prior else None
    return Checked(project, key, audit(project, dest, key), fresh, source)
