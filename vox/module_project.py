"""A direct file project, optionally with a separately verified dependency."""
from contextlib import contextmanager
from dataclasses import dataclass
from pathlib import Path
import subprocess
import tempfile

import capture
import derive
import lower
import machine
import machine_types
import machine_parallel
import parallel_runtime
import module_api
import module_build
import module_link
import user_program


@dataclass
class Proof:
    files: dict
    targets: dict
    link: module_link.Link | None
    arithmetic: machine.Module | None = None

    def audit(self, statements):
        if self.arithmetic:
            self.arithmetic.audit(self.targets, statements)
        elif self.link is None:
            user_program.audit(self.targets, statements)
        else:
            self.link.audit(statements)

    def fields(self, output):
        common = dict(targets=self.targets, log=capture.digest(output.encode()))
        if self.arithmetic:
            kind = "vox-parallel-1" if self.arithmetic.parallel else "vox-machine-1"
            return dict(**common, **self.arithmetic.extra, format=kind, modules=capture.fingerprint(self.files),
                        target=self.arithmetic.target, wraps=self.arithmetic.wraps,
                        written=self.arithmetic.written(self.targets))
        if self.link is not None:
            return dict(**common, format="vox-link-1", modules=capture.fingerprint(self.files),
                        client=self.link.client, provider=self.link.provider,
                        operations=self.link.arguments(), hypotheses=self.link.hypotheses())
        return dict(**common, format="vox-module-1", code=capture.digest(self.files["Code.antt"]))


class Project:
    def __init__(self, file, provider=None):
        self.file, self.provider = file, provider
        if provider and file.stem.casefold() == provider.stem.casefold():
            raise ValueError("choose distinct compilation units for the provider and caller")

    def sources(self, *, laws=True, overrides=None):
        # Keep user input separate from Code.antt and Lib.antt, including
        # on case-insensitive filesystems. Refuse dangling companions.
        def read(file):
            files = user_program.source(file, overrides)
            law = file.with_suffix(".antt")
            if laws and (law.is_symlink() or law.exists()):
                files["source/" + law.name] = law.read_bytes()
            return files

        files = read(self.file)
        if self.provider:
            files.update(read(self.provider))
            if "source/" + self.provider.name + "i" not in files:
                raise ValueError("--using needs an implementation and its explicit .mli")
        return files

    def objects(self, files, report):
        def names(file):
            return module_build.objects(file.name, "source/" + file.name + "i" in files)

        objects = names(self.file)
        if self.provider:
            objects.extend(names(self.provider))
        if "parallel" in report:
            objects.extend(parallel_runtime.FILES)
        return set(objects)

    def compile(self, root, files, *, inspector=None):
        build = module_build.Build(root, inspector=inspector)

        def unit(file):
            key = "source/" + file.name
            report, _ = build.unit(file.name, files[key], signature=files.get(key + "i"))
            return report

        if self.provider:
            provider = unit(self.provider)
        caller = unit(self.file)
        if self.provider:
            caller["provider"] = provider
        return caller, build.artifacts

    def translate(self, report, budget):
        body = module_api.declarations(self.file.name, report)
        if not self.provider:
            return lower.render(self.file.name, body, budget), None, None
        provider = report["provider"]
        exports = module_api.declarations(self.provider.name, provider)
        code = lower.render(self.provider.name, exports, budget)
        ops = module_api.operations(self.file.name, report, provider)
        link = module_link.Link(self.file.name, self.provider.name, ops)
        return lower.render(self.file.name, body, imports=ops), code, link

    @contextmanager
    def inspect(self, overrides=None, readers=None):
        snapshot = readers.snapshot if readers else capture.inputs
        inputs = snapshot()
        contents = self.sources(laws=False, overrides=overrides)
        with tempfile.TemporaryDirectory(prefix="vox-model-") as scratch:
            root = Path(scratch).resolve()
            if not readers:
                capture.write_snapshot(root, inputs)
            try:
                inspector = readers.get(inputs) if readers else None
                report, artifacts = self.compile(root, contents, inspector=inspector)
            except subprocess.CalledProcessError as error:
                raise RuntimeError(error.stderr or str(error)) from error
            try:
                yield root, report, artifacts
            finally:
                if readers:
                    readers.validate()
                if contents != self.sources(laws=False, overrides=overrides) or inputs != snapshot():
                    raise ValueError("changed model inputs")

    def model(self, limit):
        with self.inspect() as (_, report, _):
            return self.preview(report, limit)

    def preview(self, report, limit):
        budget = derive.Budget(limit)
        body = module_api.declarations(self.file.name, report)
        law = self.file.with_suffix(".antt").name
        record = dict(proof=False, capture=report,
                      required=[name for name, _ in module_api.required(law, report)])
        if not self.provider and machine_types.uses(body):
            return dict(**record, **machine.Module(self.file.name, report, body).model())
        code, provider, link = self.translate(report, budget)
        automatic = derive.targets(body)
        record.update(code=code.decode(), automatic=automatic)
        if link:
            # Charge linked finite obligations to the same budget, although
            # only the abstract program appears in the printed model.
            list(derive.proofs(self.file.name, body, budget))
            record.update(operations=link.arguments(), hypotheses=link.hypotheses(),
                          automatic={f"Link.check_{n}": n for n in automatic.values()},
                          providerCode=provider.decode())
        return record

    def proof(self, files, report, limit):
        budget = derive.Budget(limit)
        if not self.provider:
            law = self.file.with_suffix(".antt").name
            text = files.get("source/" + law)
            body = module_api.declarations(self.file.name, report)
            if machine_types.uses(body):
                program = machine.Module(self.file.name, report, body)
                targets = user_program.targets(law, text, report, generated=program.automatic)
                modules = program.prove(text, budget, targets)
                if program.parallel:
                    targets.update(machine_parallel.CLAIMS)
                return Proof(modules, targets, None, program)
            # Report an unsupported operation before asking the author
            # for a theorem about a program we cannot translate.
            code = lower.render(self.file.name, body, budget)
            targets = user_program.targets(law, text, report)
            return Proof({"Code.antt": code, "Lib.antt": user_program.main_module(text)}, targets, None)
        code, provider, link = self.translate(report, budget)
        modules = link.render(report, report["provider"], files, budget)
        modules.update({"Client.antt": code, "Link/Provider/Code.antt": provider})
        return Proof(modules, link.targets, link)
