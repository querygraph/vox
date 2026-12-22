"""Content-addressed local builds. Only completed and audited results are reusable."""
import errno
import json
import os
from pathlib import Path
import tempfile

import author
import capture
import editor_replay
import module_api
import module_project
import module_tools
import policy


def driver():
    return dict(driver=capture.input_identity(),
                policy=capture.identity(policy.reviewed()), rattle=policy.RATTLE)


def key_for(project, budget, sources, environment):
    scope = {"only": project.only} if project.only is not None else {}
    return dict(format="vox-build-1", module=project.file.name, **scope,
                using=project.provider.name if project.provider else None, cases=budget,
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
        author.prove(project.file, proof, jobs, budget=key["cases"],
                     provider=project.provider, shared=shared, only=project.only, progress=progress,
                     attempt=attempt)
        if inputs(project, key["cases"], jobs) != key:
            raise ValueError("build tools or inputs changed while proving")
        result = author.verify_module(project.file, proof, project.provider, only=project.only)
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
    result = author.verify_module(project.file, proof, project.provider, only=project.only)
    consistent(result, key, proof)
    if capture.fingerprint(project.sources()) != key["sources"]:
        raise ValueError("source changed during local verification")
    return result


def obtain(project, root, key, jobs, *, shared=None, progress=None, attempt=None):
    dest = root / capture.identity(key)
    fresh = False
    if not dest.exists() and not dest.is_symlink():
        fresh = publish(project, key, dest, jobs, shared, progress, attempt)
    if progress:
        progress("audit")
    return audit(project, dest, key), fresh


def checked(file, provider, root, budget, jobs, *, only=None, readers=None, progress=None):
    if jobs < 1:
        raise ValueError("expected positive jobs")
    project = module_project.Project(file, provider, only=only)
    if progress:
        progress("inputs")
    key = inputs(project, budget, jobs)
    root.mkdir(parents=True, exist_ok=True)
    root = root.resolve()
    missing = not (root / capture.identity(key)).exists()
    if missing and progress:
        progress("compile")
    shared = readers.get(key, jobs) if readers is not None and missing else None
    attempt = editor_replay.Attempt(key, readers.replay) if shared is not None and only else None
    result, fresh = obtain(project, root, key, jobs, shared=shared, progress=progress, attempt=attempt)
    if fresh and attempt is not None:
        readers.attempt = attempt
    return result, fresh, capture.identity(key)


def build(file, provider, root, budget, jobs):
    result, fresh, key = checked(file, provider, root, budget, jobs)
    report = dict(directory=result["directory"], key=key,
                  reused=not fresh, claims=result["claims"])
    report.update(module_api.conditions(result))
    return report
