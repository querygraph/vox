"""One OxCaml module and the checked libraries it uses."""
from contextlib import contextmanager
from dataclasses import dataclass
from pathlib import Path
import subprocess
import tempfile

import capture
import derive
import lower
import machine
import data_link
import machine_link
import parallel_runtime
import module_api
import module_parts
import module_build
import module_link
import user_program


@dataclass
class Proof:
    files: dict
    targets: dict
    link: module_link.Link | None
    arithmetic: machine.Module | module_parts.Mixed | None = None
    written: dict | None = None
    conditions: dict | None = None

    def audit(self, statements):
        if self.arithmetic:
            machine_link.audit(self.arithmetic, self.targets, statements)
        elif self.link is None:
            user_program.audit(self.targets, statements, self.conditions)
        else:
            self.link.audit(statements)

    def fields(self, output):
        common = dict(targets=self.targets, log=capture.digest(output.encode()))
        if self.arithmetic:
            kind = "vox-parallel-1" if self.arithmetic.parallel else "vox-machine-1"
            if isinstance(self.arithmetic, module_parts.Mixed):
                kind = "vox-mixed-1"
            if self.arithmetic.provider:
                kind = "vox-machine-link-1"
            elif self.arithmetic.relies is not None:
                kind = "vox-machine-graph-1"
                common.update(offers=self.arithmetic.offers, relies=self.arithmetic.relies)
            return dict(**common, **self.arithmetic.extra, format=kind, modules=capture.fingerprint(self.files),
                        target=self.arithmetic.target, wraps=self.arithmetic.wraps,
                        written=machine_link.written(self.arithmetic, self.targets))
        if self.link is not None:
            return dict(**common, format="vox-link-1", modules=capture.fingerprint(self.files),
                        client=self.link.client, provider=self.link.provider,
                        operations=self.link.arguments(), hypotheses=self.link.hypotheses())
        if self.conditions:
            common.update(self.conditions)
        if self.written:
            common["written"] = self.written
        return dict(**common, format="vox-module-1", code=capture.digest(self.files["Code.antt"]))


def below(uses):
    """Every library under these, each once and after its own libraries."""
    return tuple(dict.fromkeys(p for library in uses for p in (*library.closure, library)))


class Project:
    def __init__(self, file, uses=(), *, only=None, offered=False):
        self.file, self.uses = file, tuple(uses)
        self.only = only
        # A library also proves the rules that its callers assume.
        self.offered = offered
        self.closure = below(self.uses)
        if only is not None and not only:
            raise ValueError("provide a top-level function name after --only")
        names = [p.file.stem.casefold() for p in (*self.closure, self)]
        if len(set(names)) != len(names):
            raise ValueError("choose distinct compilation units for the provider and caller")

    @property
    def provider(self):
        """The library of a data pair, which is checked in the same run as its caller."""
        if self.closure:
            library, = self.closure
            return library.file
        return None

    def sources(self, *, laws=True, overrides=None, partial=False):
        # Keep user input separate from Code.antt and Lib.antt. Allow
        # missing files only for comparisons against an earlier build.
        def read(file):
            return user_program.source(file, overrides, laws=laws, partial=partial)

        files = read(self.file)
        for library in self.closure:
            files.update(read(library.file))
            if not partial and "source/" + library.file.name + "i" not in files:
                raise ValueError(f"{library.file.name} needs an explicit .mli before another module can use it")
        return files

    def objects(self, files, report):
        def names(file):
            return module_build.objects(file.name, "source/" + file.name + "i" in files)

        objects = names(self.file)
        for library in self.closure:
            objects.extend(names(library.file))
        if "parallel" in report:
            objects.extend(parallel_runtime.files(report["parallel"]))
        return set(objects)

    def compile(self, root, files, *, inspector=None, jobs=None):
        build = module_build.Build(root, inspector=inspector, jobs=jobs)

        def unit(file):
            key = "source/" + file.name
            report, _ = build.unit(file.name, files[key], signature=files.get(key + "i"),
                                   only=self.only if file == self.file else None)
            return report

        libraries = []
        for library in self.closure:
            libraries.append(unit(library.file))
            machine_link.check_provider(library.file.name, libraries[-1])
        caller = unit(self.file)
        if libraries:
            caller["libraries"] = libraries
        return caller, build.artifacts

    def translate(self, report, budget, *, manual=()):
        body = module_api.declarations(self.file.name, report)
        if not self.provider:
            return lower.render(self.file.name, body, budget, manual=manual), None, None
        provider = module_api.library(report)
        exports = module_api.declarations(self.provider.name, provider)
        for file, declarations in [(self.file, body), (self.provider, exports)]:
            for d in declarations:
                if d["kind"] == "function" and any(
                        list(data_link.imported(t)) for t in [*d["inputs"], d["output"]]):
                    from diagnostics import Issue
                    raise Issue(file.name, d["span"], "V201", "unsupported",
                                "use imported data families at a direct parallel map")
                if any(ty[0] == "arrow" for ty in d.get("inputs", ())):
                    from diagnostics import Issue
                    raise Issue(file.name, d["span"], "V201", "unsupported",
                                "keep higher-order functions in a single module without --using")
        code = lower.render(self.provider.name, exports, budget, symbolic=False)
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

    def model(self, limit, *, goals_only=False):
        with self.inspect() as (_, report, _):
            manual = set()
            if not goals_only and not self.closure:
                manual = user_program.manual(user_program.companion(self.file))
            provider_manual = (user_program.manual(user_program.companion(self.provider))
                               if len(self.closure) == 1 and not goals_only else ())
            return self.preview(report, limit, goals_only=goals_only, manual=manual,
                                provider_manual=provider_manual)

    def preview(self, report, limit, *, goals_only=False, manual=(), provider_manual=()):
        budget = derive.Budget(limit)
        body = module_api.declarations(self.file.name, report)
        law = self.file.with_suffix(".antt").name
        record = dict(proof=False, capture=report, **module_api.selections(report),
                      required=[name for name, _ in module_api.required(law, report)])
        program = machine_link.read(self, report, body)
        if isinstance(program, module_parts.Mixed):
            return dict(**record, **program.model(budget, manual, goals_only))
        if program:
            if program.provider:
                other = self.provider.with_suffix(".antt").name
                record["required"] += [machine_link.PREFIX + name
                                      for name, _ in module_api.required(other, module_api.library(report))]
            return dict(**record, **machine_link.model(program, budget, provider_manual, goals_only))
        automatic = derive.targets(body)
        if goals_only:
            manual = set(automatic.values())
        code, provider, link = self.translate(report, budget, manual=manual)
        if not link:
            record.update(module_api.data_conditions(body))
            record["goals"] = {d["name"]: lower.goal(d) for d in derive.marked(body)
                               if d.get("public", True)}
            record["written"] = lower.written(body, manual)
            automatic = {claim: fn for claim, fn in automatic.items() if fn not in manual}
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
        body = module_api.declarations(self.file.name, report)
        program = machine_link.read(self, report, body)
        if program:
            modules, targets = machine_link.prove(program, files, report, budget)
            return Proof(modules, targets, None, program)
        if not self.provider:
            law = self.file.with_suffix(".antt").name
            text = files.get("source/" + law)
            # Report an unsupported operation before asking the author
            # for a theorem about a program we cannot translate.
            authored = user_program.manual((text or b"").decode())
            code = lower.render(self.file.name, body, budget, manual=authored)
            targets = user_program.targets(law, text, report, generated=derive.targets(body))
            written = lower.written(body, authored)
            return Proof({"Code.antt": code, "Lib.antt": user_program.main_module(text)},
                         targets, None, written=written, conditions=module_api.data_conditions(body))
        code, provider, link = self.translate(report, budget)
        modules = link.render(report, module_api.library(report), files, budget)
        modules.update({"Client.antt": code, "Link/Provider/Code.antt": provider})
        return Proof(modules, link.targets, link)
