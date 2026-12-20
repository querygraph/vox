"""The checked units of a directory. Dependencies use the existing --using rule."""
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
    units = {}
    targets = {}
    providers = set()

    def unit(name):
        if not isinstance(name, str) or not user_program.FILENAME.fullmatch(name):
            raise ValueError(f"expected a local .ml filename in {FILE}")
        if units.setdefault(name.casefold(), name) != name:
            raise ValueError(f"ambiguous case of unit {name}")
        return folder / name

    for item in obj["modules"]:
        if isinstance(item, str):
            target, provider = unit(item), None
        elif isinstance(item, dict) and set(item) == {"file", "using"}:
            target, provider = unit(item["file"]), unit(item["using"])
            providers.add(provider)
        else:
            raise ValueError(f"expected a .ml name or file and using in {FILE}")
        if target in targets:
            raise ValueError(f"duplicate target {target.name}")
        targets[target] = Project(target, provider)

    # A unit may be a checked root and a shared provider, but the
    # provider itself must stand alone in every compilation.
    for provider in providers:
        if provider in targets and targets[provider].provider:
            raise ValueError(f"{provider.name} as a provider cannot depend on another unit")
    return targets


def check_paths(project):
    for source in (project.file, project.provider):
        if source:
            for ext in (".ml", ".mli", ".antt"):
                p = source.with_suffix(ext)
                if p.is_symlink() or p.exists() and not p.is_file():
                    raise ValueError(f"expected a regular file for {p.name}")


@dataclass
class Plan:
    folder: Path
    digest: str
    targets: dict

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
