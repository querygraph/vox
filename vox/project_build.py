"""Verify a set of standalone modules and checked client/provider pairs."""
from concurrent.futures import ThreadPoolExecutor

import capture
import module_cache
import module_tools
import project_manifest
import project_reader
import project_store as store


def shares(keys, root, jobs):
    """Allocate Dune and kernel jobs to the modules needing fresh proofs."""
    missing = [file for file, key in keys.items() if not (root / capture.identity(key)).exists()]
    if not missing:
        return {}
    each, extra = divmod(jobs, len(missing))
    return {file: max(1, each + (i < extra)) for i, file in enumerate(missing)}


def build(folder, out, budget, jobs):
    result, _ = checked(folder, out, budget, jobs)
    return result


def checked(folder, out, budget, jobs):
    """Keep the per-target evidence available for a single project report."""
    if jobs < 1:
        raise ValueError("expected positive jobs")
    plan = project_manifest.read(folder)
    snapshot = plan.snapshot()
    root = out or store.local(folder)
    root.mkdir(parents=True, exist_ok=True)
    root = root.resolve()
    # Hash the toolchain once before the group. A fresh module
    # checks it again before publication, just like a single build.
    env = dict(**module_cache.driver(), toolchain=module_tools.identity(jobs))
    keys = {file: module_cache.key_for(project, budget, snapshot[file.name], env)
            for file, project in plan.targets.items()}
    fresh_jobs = shares(keys, root, jobs)

    def obtain(project):
        file = project.file
        key = keys[file]
        if file in fresh_jobs:
            proof, fresh = module_cache.obtain(project, root, key, fresh_jobs[file], shared=shared)
        else:
            proof = module_cache.audit(project, root / capture.identity(key), key)
            fresh = False
        return (project, key, proof), fresh

    # Only misses launch compilers or kernels. If every entry is warm,
    # one worker can audit the small files in manifest order without
    # making several threads contend for the same interpreter.
    workers = min(jobs, max(1, len(fresh_jobs)))
    with project_reader.prepare(len(fresh_jobs), env["driver"], jobs) as shared:
        with ThreadPoolExecutor(max_workers=workers) as executor:
            results = list(executor.map(obtain, plan.targets.values()))
    entries = [entry for entry, _ in results]
    report, objects = store.describe(plan, budget, entries)
    plan.validate(snapshot)
    dest = store.assemble(root, report, objects)
    plan.validate(snapshot)
    capture.publish(store.selection(folder, root), dest.name)
    result = dict(**report, directory=str(dest),
                  built=[p.file.name for (p, _, _), fresh in results if fresh],
                  reused=[p.file.name for (p, _, _), fresh in results if not fresh])
    return result, entries


def verify(folder, dest):
    """Reconstruct the aggregate offline from each original proof record."""
    plan = project_manifest.read(folder)
    if dest is None:
        dest = store.latest(folder)
        if not dest:
            raise ValueError("no local project result, run vox build first")
    result = store.record(dest)
    if dest.parent.name != "projects" or dest.parent.is_symlink():
        raise ValueError("expected a link directory in the original local store")
    root = dest.resolve().parent.parent
    budget = result["cases"]
    if type(budget) is not int or budget < 0:
        raise ValueError("invalid project case budget")
    snapshot = plan.snapshot(partial=True)
    for file in plan.targets:
        stale = store.changed(plan, result, file, snapshot[file.name])
        if stale:
            raise stale

    env = module_cache.driver()
    entries = []
    for file, project in plan.targets.items():
        item = result["modules"][file.name]
        path = root / store.identifier(item["key"])
        # Reuse the historical tool identity offline. The build
        # command checks it against the installed tools on a hit.
        if "toolchain" not in env:
            env["toolchain"] = module_cache.receipt(path)["toolchain"]
        key = module_cache.key_for(project, budget, snapshot[file.name], env)
        proof = module_cache.audit(project, path, key)
        entries.append((project, key, proof))
    report, _ = store.describe(plan, budget, entries)
    store.check(dest, report)
    plan.validate(snapshot)
    return dict(**report, directory=str(dest.resolve()))
