"""Isolated native compilation for authored laws.

An explicit signature is compiled first in the same directory. Keep the
CMI and both typed annotations, including where they found each import.
"""
import json
import os
from pathlib import Path
import shutil
import subprocess

import capture
import diagnostics
from units import import_digests

READER = "vox/inspect.bc"


def objects(name, explicit):
    extensions = [".cmi", ".cmx", ".o", ".cmt"]
    if explicit:
        extensions.append(".cmti")
    return [Path(name).with_suffix(ext).name for ext in extensions]


class Build:
    def __init__(self, root):
        capture.build_targets(root, [READER], quiet=True)
        self.reader = root / "_build/default" / READER
        self.work = root / "client"
        self.work.mkdir()
        compiler = shutil.which("ocamlopt.opt")
        if not compiler:
            raise ValueError("expected ocamlopt.opt from the 5.4.0+ox switch")
        self.compiler = Path(compiler).resolve()
        self.env = os.environ.copy()
        self.env.pop("OCAMLPARAM", None)
        version = self.query("-version")
        if version != "5.4.0+ox":
            raise ValueError(f"expected OxCaml 5.4.0+ox, got {version}")
        self.int_bits = int(self.query("-config-var", "int_size"))
        self.identity = dict(version=version, sha256=capture.digest(self.compiler.read_bytes()))
        self.stdlib = Path(self.query("-where"))
        self.resolved = {}
        self.artifacts = {}

    def query(self, *options):
        return subprocess.check_output([self.compiler, *options], env=self.env, text=True).strip()

    def compile(self, file, contents, kind):
        file.write_bytes(contents)
        command = [str(self.compiler), "-O3", "-bin-annot", "-c", file.name]
        result = subprocess.run(command, cwd=self.work, capture_output=True, env=self.env, text=True)
        if result.returncode:
            raise diagnostics.typing(file.name, result.stderr)
        annotation = file.with_suffix(".cmti" if file.suffix == ".mli" else ".cmt")
        imports = list(self.resolved) if kind == "module" else []
        report = subprocess.run([self.reader, kind, file, annotation, *imports], cwd=self.work,
                                capture_output=True, text=True)
        if report.returncode:
            raise diagnostics.unsupported(file.name, report.stderr)
        data = json.loads(report.stdout)
        if data["argv"] != command or file.read_bytes() != contents:
            raise ValueError("changed compiler invocation or source")
        data["interfaces"] = import_digests(self.reader, data, [self.stdlib],
                                           self_cmi=file.with_suffix(".cmi"), resolved=self.resolved)
        return data

    def unit(self, name, contents, kind="module", signature=None):
        file = self.work / name
        if self.resolved and file.with_suffix(".cmi").exists():
            raise ValueError("each compilation unit needs its own name")
        if signature is not None:
            public = self.compile(file.with_suffix(".mli"), signature, "module-interface")
        data = self.compile(file, contents, kind)
        native = {key: (self.work / key).read_bytes() for key in objects(name, signature is not None)}
        if capture.digest(self.compiler.read_bytes()) != self.identity["sha256"]:
            raise ValueError("changed compiler")
        if any((self.work / key).read_bytes() != saved for key, saved in self.artifacts.items()):
            raise ValueError("changed object while compiling a dependency")
        self.artifacts.update(native)
        if self.int_bits != data["intBits"]:
            raise ValueError("native compiler and reader disagree on integer width")
        data["compiler"] = self.identity
        if signature is not None:
            unit = data["unit"]
            cmi = capture.digest(native[file.with_suffix(".cmi").name])
            if (unit != public["unit"] or any(
                    info["imports"].get(unit) != public["digest"] or info["interfaces"].get(unit) != cmi
                    for info in (data, public))):
                raise ValueError("typed signature, implementation and native interface disagree")
            data["signature"] = public
            self.resolved[unit] = file.with_suffix(".cmi")
        return data, native
