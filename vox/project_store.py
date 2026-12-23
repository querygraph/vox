"""Publish one link directory only after every required check succeeds."""
import errno
import json
import os
from pathlib import Path
import re
import tempfile

import capture
import module_api
from diagnostics import Issue, START
from project_manifest import FILE, unique

FORMAT = "vox-project-2"
RESULT = "project.json"
ARGS = "link.args0"


def local(folder):
    root = folder / "_build" / "vox"
    if root.parent.is_symlink() or root.is_symlink():
        raise ValueError("unexpected link in the local project store")
    return root


def identifier(value):
    if not isinstance(value, str) or not re.fullmatch(r"[0-9a-f]{64}", value):
        raise ValueError("expected a local project key")
    return value


def load(file):
    if file.is_symlink() or not file.is_file():
        raise ValueError("incomplete project record")
    return json.loads(file.read_bytes(), object_pairs_hook=unique)


def selection(folder, store):
    # Keep independent projects separate even in a shared --out.
    tag = capture.identity(str(folder.resolve()))
    return store / "projects" / ("last-" + tag + ".json")


def latest(folder):
    store = local(folder)
    file = selection(folder, store)
    # The editor must not follow paths out of the workspace.
    if any(p.is_symlink() for p in (file.parent, file)):
        raise ValueError("unexpected link in the local project store")
    if not file.exists():
        return None
    return file.parent / identifier(load(file))


def record(dest):
    if dest.is_symlink() or not dest.is_dir():
        raise ValueError("missing or linked project directory")
    data = load(dest / RESULT)
    if (not isinstance(data, dict) or data.get("format") != FORMAT
            or capture.identity(data) != dest.name):
        raise ValueError("changed project record")
    return data


def changed(plan, result, file, sources):
    """Identify changes for one open client without treating a record as proof."""
    if plan.digest != result["manifest"]:
        names = [FILE]
    else:
        saved = result["modules"][file.name]["sources"]
        names = [Path(p).name for p in sorted(set(saved) | set(sources))
                 if saved.get(p) != sources.get(p)]
    if names:
        return Issue(file.name, START, "V304", "stale",
                     "Rebuild with vox build . after changes to " + ", ".join(names) + ".",
                     changed=names)


def describe(plan, budget, entries):
    modules, objects, link = {}, {}, []
    # One order for a build and for the check of its saved record.
    order = list(plan.modules)
    for entry in sorted(entries, key=lambda e: order.index(e.project.file.name)):
        project, key, proof = entry.project, entry.key, entry.proof
        name = project.file.name
        modules[name] = dict(key=capture.identity(key), using=key["using"].get(name, []),
                             sources=key["sources"], claims=proof["claims"])
        modules[name].update(module_api.conditions(proof))
        # Omitted functions can import extra native units. Keep their
        # link dependencies separate from the verified scheduler calls.
        units = list(proof.get("linkRuntime", proof.get("parallel", {}).get("runtime", [])))
        units.extend(p.file.with_suffix(".cmx").name for p in project.closure)
        units.append(project.file.with_suffix(".cmx").name)
        for unit in units:
            if unit not in link:
                link.append(unit)
            for suffix in (".cmi", ".cmx", ".o"):
                path = Path(unit).with_suffix(suffix).name
                digest = proof["native"][path]
                source = Path(proof["directory"]) / path
                # This includes shared providers and the scheduler.
                if objects.setdefault(path, (digest, source))[0] != digest:
                    raise ValueError("conflicting native versions of " + path)
    if len({x.casefold() for x in link}) != len(link):
        raise ValueError("ambiguous native unit names")
    report = dict(format=FORMAT, manifest=plan.digest, cases=budget, modules=modules,
                  native={p: d for p, (d, _) in objects.items()}, link=link)
    return report, {p: src for p, (_, src) in objects.items()}


def arguments(dest, link):
    # Keep a path containing spaces or newlines a single argument.
    root = dest.resolve()
    files = (root / name for name in link)
    return b"".join(os.fsencode(v) + b"\0" for v in ("-I", root, *files))


def check(dest, expected):
    files = {RESULT, ARGS, *expected["native"]}
    if record(dest) != expected or set(p.name for p in dest.iterdir()) != files:
        raise ValueError("different project contents")
    args = dest / ARGS
    if args.is_symlink() or not args.is_file() or args.read_bytes() != arguments(dest, expected["link"]):
        raise ValueError("changed project link arguments")
    for name, digest in expected["native"].items():
        file = dest / name
        if file.is_symlink() or not file.is_file() or capture.digest(file.read_bytes()) != digest:
            raise ValueError("changed link object " + name)


def assemble(store, report, objects):
    root = store / "projects"
    root.mkdir(exist_ok=True)
    if root.is_symlink():
        raise ValueError("unexpected link in the project store")
    dest = root / capture.identity(report)
    if not dest.exists() and not dest.is_symlink():
        with tempfile.TemporaryDirectory(dir=root, prefix=".vox-") as temp:
            stage = Path(temp) / "entry"
            stage.mkdir()
            for name, source in objects.items():
                data = source.read_bytes()
                if source.is_symlink() or capture.digest(data) != report["native"][name]:
                    raise ValueError("changed object during project assembly")
                (stage / name).write_bytes(data)
            (stage / ARGS).write_bytes(arguments(dest, report["link"]))
            capture.publish(stage / RESULT, report)
            try:
                os.rename(stage, dest)
            except OSError as exc:
                if exc.errno not in (errno.EEXIST, errno.ENOTEMPTY):
                    raise
    check(dest, report)
    return dest
