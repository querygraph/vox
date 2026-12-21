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
import compiler_build
import diagnostics
import parallel_runtime
from units import import_digests

def objects(name, explicit):
    extensions = [".cmi", ".cmx", ".o", ".cmt"]
    if explicit:
        extensions.append(".cmti")
    return [Path(name).with_suffix(ext).name for ext in extensions]


def reader(root, jobs=None):
    return compiler_build.reader(root, environment())


def native():
    binary = shutil.which("ocamlopt.opt")
    if not binary:
        raise ValueError("expected ocamlopt.opt from the 5.4.0+ox switch")
    return Path(binary).resolve()


def environment():
    env = os.environ.copy()
    env.pop("OCAMLPARAM", None)
    return env


def compiler_info(compiler):
    output = subprocess.check_output([compiler, "-config"], env=environment(), text=True)
    config = dict(line.split(": ", 1) for line in output.splitlines() if ": " in line)
    version = config["version"]
    if version != "5.4.0+ox":
        raise ValueError(f"expected OxCaml 5.4.0+ox, got {version}")
    return config


class Inspector:
    """Reader and compiler settings for one native compilation."""

    def __init__(self, tool, inputs=None, *, config=None, digest=capture.file_digest):
        self.tool, self.inputs = tool, inputs
        self.config, self.digest = config, digest

    def parallel(self, root, jobs):
        return parallel_runtime.build(root, self.inputs, self.tool, jobs)


class Build:
    def __init__(self, root, *, inspector=None, jobs=None):
        self.jobs = jobs
        self.root = root
        self.inspector = inspector or Inspector(reader(root, jobs))
        self.reader = self.inspector.tool
        self.work = root / "client"
        self.work.mkdir()
        self.compiler = native()
        self.env = environment()
        self.digest = self.inspector.digest
        before = self.digest(self.compiler)
        config = self.inspector.config or compiler_info(self.compiler)
        self.int_bits = int(config["int_size"])
        self.identity = dict(version=config["version"], sha256=before)
        self.stdlib = Path(config["standard_library"])
        self.resolved = {}
        self.artifacts = {}
        self.runtime = None

    def compile(self, file, contents, kind):
        file.write_bytes(contents)
        command = [str(self.compiler), "-O3", "-bin-annot", "-c", file.name]

        def compile_once():
            return subprocess.run(command, cwd=self.work, capture_output=True, env=self.env, text=True)

        result = compile_once()
        # The signature may mention the abstract pool before the
        # implementation calls init. Both see exactly the same objects.
        if (result.returncode and self.runtime is None and kind in ("module", "module-interface")
                and "Unbound module Aurox" in result.stderr):
            # Only a request to make the dependency available. A typed
            # call must still resolve to the actual signature UID below.
            reserved = {s.casefold() for s in (*parallel_runtime.STEMS, parallel_runtime.ADAPTER)}
            if any(unit.casefold() in reserved for unit in [file.stem, *self.resolved]):
                raise ValueError("choose unit names distinct from Aurox and its scheduler")
            self.runtime, objects = self.inspector.parallel(self.root, self.jobs)
            for name, binary in objects.items():
                (self.work / name).write_bytes(binary)
            self.artifacts.update(objects)
            result = compile_once()
        if result.returncode:
            raise diagnostics.typing(file.name, result.stderr)
        return command

    def read(self, file, kind, signature, only):
        args = [self.reader, kind, file, file.with_suffix(".cmt")]
        if only is not None:
            args.extend(["--only", only])
        interface = file.with_suffix(".mli")
        if signature is not None:
            args.extend(["--interface", interface, file.with_suffix(".cmti")])
        if kind == "module":
            args.extend(self.resolved)
        report = subprocess.run(args, cwd=self.work, capture_output=True, text=True)
        if report.returncode:
            # Only compiler locations from these two files can select a path.
            in_spec = signature is not None and report.stderr.startswith(interface.name + ":")
            raise diagnostics.unsupported(interface.name if in_spec else file.name, report.stderr)
        return json.loads(report.stdout)

    def bind(self, file, contents, kind, command, data):
        if data["argv"] != command or file.read_bytes() != contents:
            raise ValueError("changed compiler invocation or source")
        search = [self.stdlib]
        if self.runtime:
            if kind == "module":
                data["parallel"] = parallel_runtime.select(self.runtime, data)
                if "scheduler" not in data["parallel"]:
                    for name in parallel_runtime.EXTRA:
                        self.artifacts.pop(name, None)
            search.insert(0, self.work)
        data["interfaces"] = import_digests(self.reader, data, search,
                                           self_cmi=file.with_suffix(".cmi"), resolved=self.resolved)

    def unit(self, name, contents, kind="module", signature=None, *, only=None):
        file = self.work / name
        if self.resolved and file.with_suffix(".cmi").exists():
            raise ValueError("each compilation unit needs its own name")
        if signature is not None:
            spec = file.with_suffix(".mli")
            public_command = self.compile(spec, signature, "module-interface")
        command = self.compile(file, contents, kind)
        data = self.read(file, kind, signature, only)
        if signature is not None:
            public = data["signature"]
            self.bind(spec, signature, "module-interface", public_command, public)
        self.bind(file, contents, kind, command, data)
        native = {key: (self.work / key).read_bytes() for key in objects(name, signature is not None)}
        if self.digest(self.compiler) != self.identity["sha256"]:
            raise ValueError("changed compiler")
        if any((self.work / key).read_bytes() != saved for key, saved in self.artifacts.items()):
            raise ValueError("changed object while compiling a dependency")
        self.artifacts.update(native)
        parallel_runtime.validate_objects(data, self.artifacts)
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
            self.resolved[unit] = file.with_suffix(".cmi")
        return data, native
