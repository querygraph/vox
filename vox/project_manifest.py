"""The checked units of a directory and the libraries each of them uses."""
from dataclasses import dataclass
import json
from pathlib import Path

import capture
from module_project import Project
import user_program

FILE = "vox.project.json"


def unique(pairs):
    fields = dict(pairs)
    if len(fields) != len(pairs):
        raise ValueError(f"duplicate key in {FILE}")
    return fields


def parse(folder, data):
    obj = json.loads(data, object_pairs_hook=unique)
    if (not isinstance(obj, dict) or set(obj) != {"modules"}
            or not isinstance(obj["modules"], list) or not obj["modules"]):
        raise ValueError(f"expected a nonempty modules list in {FILE}")
    units, uses = {}, {}

    def unit(name):
        if not isinstance(name, str) or not user_program.FILENAME.fullmatch(name):
            raise ValueError(f"expected a local .ml filename in {FILE}")
        if units.setdefault(name.casefold(), name) != name:
            raise ValueError(f"ambiguous case of unit {name}")
        return folder / name

    for item in obj["modules"]:
        if isinstance(item, str):
            target, libraries = unit(item), []
        elif isinstance(item, dict) and set(item) == {"file", "using"}:
            target, using = unit(item["file"]), item["using"]
            libraries = [unit(name) for name in (using if isinstance(using, list) else [using])]
            if not libraries or len(set(libraries)) != len(libraries):
                raise ValueError(f"list each library of {target.name} once in {FILE}")
        else:
            raise ValueError(f"expected a .ml name or file and using in {FILE}")
        if target in uses:
            raise ValueError(f"duplicate target {target.name}")
        uses[target] = libraries
    return connect(uses)


def connect(uses):
    """Make one project of each module and share it between its callers."""
    projects, path = {}, []
    libraries = {lib for found in uses.values() for lib in found}

    def visit(file):
        if file in path:
            cycle = [*path[path.index(file):], file]
            steps = ", ".join(f"{a.name} uses {b.name}" for a, b in zip(cycle, cycle[1:]))
            raise ValueError(f"cycle in {FILE}, {steps}")
        if file not in projects:
            path.append(file)
            below = tuple(visit(lib) for lib in uses.get(file, ()))
            path.pop()
            projects[file] = Project(file, below, offered=file in libraries)
        return projects[file]

    return {file: visit(file) for file in uses}


def select(file, using=(), *, only=None):
    """Find one module in its project, or connect it to the libraries named by the caller."""
    plan = read(file.parent, optional=True)
    listed = {p.file.resolve(): p for p in plan.modules.values()} if plan else {}
    found = listed.get(file.resolve())
    if using:
        libraries = tuple(listed.get(lib.resolve()) or Project(lib, offered=True) for lib in using)
        if found and {p.file.resolve() for p in found.uses} != {p.file.resolve() for p in libraries}:
            raise ValueError(f"different libraries for {file.name} in {FILE}")
        return Project(file, libraries, only=only, offered=bool(found and found.offered))
    if found:
        return Project(file, found.uses, only=only, offered=found.offered)
    return Project(file, only=only)


def check_paths(project):
    for unit in (*project.closure, project):
        for ext in (".ml", ".mli", ".antt"):
            p = unit.file.with_suffix(ext)
            if p.is_symlink() or p.exists() and not p.is_file():
                raise ValueError(f"expected a regular file for {p.name}")


@dataclass
class Plan:
    folder: Path
    digest: str
    targets: dict

    @property
    def modules(self):
        """Every module by name, each library before the first module that uses it."""
        return {p.file.name: p for target in self.targets.values() for p in (*target.closure, target)}

    def snapshot(self, *, partial=False):
        result = {}
        shared = {}
        for file, project in self.targets.items():
            check_paths(project)
            hashes = capture.fingerprint(project.sources(partial=partial))
            for source, digest in hashes.items():
                if shared.setdefault(source, digest) != digest:
                    raise ValueError("a shared file changed while reading the project")
            result[file.name] = hashes
        return result

    def validate(self, saved):
        now = read(self.folder)
        if self.digest != now.digest or saved != now.snapshot():
            raise ValueError("changed project during verification")


def read(folder, *, optional=False):
    path = folder / FILE
    if path.is_symlink() or path.exists() and not path.is_file():
        raise ValueError(f"expected a regular {FILE}")
    if not path.exists():
        if optional:
            return None
        raise ValueError(f"create {path} with the modules to check")
    data = path.read_bytes()
    return Plan(folder, capture.digest(data), parse(folder, data))
