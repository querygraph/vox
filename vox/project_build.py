"""Prove a set of modules and the libraries under them, each module once."""
from concurrent.futures import ThreadPoolExecutor
from contextlib import nullcontext

import author
import capture
import machine_link
import module_api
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


def promising(project):
    """Start on a library with contracts before a caller turns out to need it."""
    return any(b"vox.ensures" in text for name, text in project.sources(laws=False).items()
               if name.startswith("source/" + project.file.stem + "."))


def prove(projects, root, budget, jobs, *, readers=None, progress=None):
    """Return the evidence of these modules, after that of every library they rely on."""
    if jobs < 1:
        raise ValueError("expected positive jobs")
    if progress:
        progress("inputs")
    root.mkdir(parents=True, exist_ok=True)
    root = root.resolve()
    # Hash the toolchain once before the group. A fresh module
    # checks it again before publication, just like a single build.
    env = dict(**module_cache.driver(), toolchain=module_tools.identity(jobs))
    done = {}
    first = [lib for p in projects for lib in p.closure if promising(lib)]
    batch = list({p.file: p for p in (*first, *projects)}.values())
    while batch:
        done.update(run(batch, root, budget, jobs, env, readers, progress))
        batch = [lib for checked in list(done.values())
                 for _, lib in author.modules_below(checked.project, checked.proof) if lib.file not in done]
        batch = list({p.file: p for p in batch}.values())
    machine_link.agree([checked.proof for checked in done.values()])
    wanted = {p.file for p in projects}
    return [c for file, c in done.items() if file not in wanted] + [done[p.file] for p in projects]


def run(batch, root, budget, jobs, env, readers, progress):
    keys = {p.file: module_cache.key_for(p, budget, capture.fingerprint(p.sources()), env) for p in batch}
    fresh_jobs = shares(keys, root, jobs)
    # An editor keeps its reader. Otherwise build one for the group.
    if readers is not None and fresh_jobs:
        source = nullcontext(readers.get(dict(env), jobs))
    else:
        source = project_reader.prepare(len(fresh_jobs), env["driver"], jobs)

    def obtain(project):
        # Report the progress of the requested module, not of its libraries.
        report = progress if project is batch[-1] else None
        if report and project.file in fresh_jobs:
            report("compile")
        return module_cache.obtain(project, root, keys[project.file], fresh_jobs.get(project.file, 1),
                                   shared=shared, progress=report)

    # Only misses launch compilers or kernels. If every entry is warm,
    # one worker can audit the small files in order without making
    # several threads contend for the same interpreter.
    workers = min(jobs, max(1, len(fresh_jobs)))
    with source as shared, ThreadPoolExecutor(max_workers=workers) as executor:
        return {c.project.file: c for c in executor.map(obtain, batch)}


def single(project, root, budget, jobs):
    """Build one module. Its directory has the objects of the libraries too."""
    module = prove([project], root, budget, jobs)[-1]
    result = dict(directory=module.proof["directory"], key=capture.identity(module.key),
                  reused=not module.fresh, claims=module.proof["claims"])
    result.update(module_api.conditions(module.proof))
    return result


def build(folder, out, budget, jobs):
    result, _ = checked(folder, out, budget, jobs)
    return result


def checked(folder, out, budget, jobs):
    """Keep the per-target evidence available for a single project report."""
    plan = project_manifest.read(folder)
    snapshot = plan.snapshot()
    root = out or store.local(folder)
    entries = prove(list(plan.targets.values()), root, budget, jobs)
    root = root.resolve()
    report, objects = store.describe(plan, budget, entries)
    plan.validate(snapshot)
    dest = store.assemble(root, report, objects)
    plan.validate(snapshot)
    capture.publish(store.selection(folder, root), dest.name)
    fresh = [c for c in entries if c.fresh]
    result = dict(**report, directory=str(dest),
                  built=[c.project.file.name for c in fresh],
                  # These share the kernel run of an identical earlier proof.
                  recompiled=[c.project.file.name for c in fresh if c.source],
                  reused=[c.project.file.name for c in entries if not c.fresh])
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
    known = plan.modules
    if not set(p.name for p in plan.targets) <= set(result["modules"]) <= set(known):
        raise ValueError("different modules in the project record")
    for name, item in result["modules"].items():
        project = known[name]
        path = root / store.identifier(item["key"])
        # Reuse the historical tool identity offline. The build
        # command checks it against the installed tools on a hit.
        if "toolchain" not in env:
            env["toolchain"] = module_cache.receipt(path)["toolchain"]
        key = module_cache.key_for(project, budget, capture.fingerprint(project.sources()), env)
        entries.append(module_cache.Checked(project, key, module_cache.audit(project, path, key)))
    for entry in entries:
        for _, library in author.modules_below(entry.project, entry.proof):
            if library.file.name not in result["modules"]:
                raise ValueError("missing the proof of " + library.file.name)
    machine_link.agree([entry.proof for entry in entries])
    report, _ = store.describe(plan, budget, entries)
    store.check(dest, report)
    plan.validate(snapshot)
    return dict(**report, directory=str(dest.resolve()))
