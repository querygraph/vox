"""Check authored laws over a native module, decision or TypeSec client.

This is a fresh project build. It never updates the reviewed statement
lock or the current release evidence. The author reviews the law's type.
"""
from itertools import product
import json
from pathlib import Path
import re
import subprocess
import tempfile

import capture
from contracts import negative_programs, recall
import diagnostics
import machine_link
import model
import module_api
import module_build
import module_project
import parallel_runtime
import policy
from recall import check_probe
import replay
import schedules
import tables
import user_program
from units import RECALL, RECALL_TEST, VERIFIED

# Library proofs written by vox prove, next to the proof that needs them.
LIBRARIES = "libraries"

HEADER = """from std.Bool use Bool, false, true
from std.Path use refl, ◌≡◌
"""
AGREES = ('(a : "std.Bool.Bool") → (b : "std.Bool.Bool") → '
          '"std.Path.◌≡◌" {0} "std.Bool.Bool" ("vox.keep" a b) ("vox.wanted" a b)')


def boolean(rows):
    lines = ["abbrev keep : Bool → Bool → Bool"]
    cases = ["agrees : (a b : Bool) → keep a b ≡ wanted a b"]
    for (a, b), row in zip(product(tables.BITS, repeat=2), rows, strict=True):
        if row["inputs"] != [a, b]:
            raise ValueError("wrong arguments for keep")
        result, = tables.checked("keep", row["outputs"], (tables.BITS,))
        lines.append(f"keep {a} {b} = {result}")
        # The implementation only supplies the left side of the equation.
        cases.append(f"agrees {a} {b} = refl")
    return "\n".join(lines), "\n".join(cases)


def compile_recall(root):
    capture.build(root, tools=True, library=True, recall=True, quiet=True)
    data = capture.capture(root, slots=True, pool=True, library=True, recall=True)
    program = model.program(data)
    if 2 * program["limit"] > program["maximum"]:
        raise ValueError("no room for terminal cursor increments")
    data["schedules"] = schedules.check(program)
    data["probe"] = subprocess.check_output([root / "_build/default" / RECALL_TEST],
                                             text=True, timeout=120).strip()
    check_probe(data["probe"])
    return data, program


def sources(project, is_recall, module):
    if module:
        return module.sources()
    implementations = ["verified.ml", "recall.ml"] if is_recall else ["decision.ml"]
    return {name: (project / name).read_bytes() for name in [*implementations, "Spec.antt", "Law.antt"]}


def assemble(root, data, is_recall):
    spec, law = (data[name].decode() for name in ("Spec.antt", "Law.antt"))
    # AnTT requires the import paragraph before the first declaration.
    imports = ""
    if spec.startswith("from "):
        imports, separator, spec = spec.partition("\n\n")
        if not separator or any(not re.fullmatch(r"from std\.[\w.]+ use [\w ,◌&]+", line)
                                for line in imports.splitlines()):
            raise ValueError("use simple std imports, then a blank line in Spec.antt")
    native = {}
    if is_recall:
        report, program = compile_recall(root)
        base = replay.render(program, "recall").decode()
        terms = [base, spec, law]
        claims = (*recall.claims, "law")
    else:
        report, native = module_build.Build(root).unit("decision.ml", data["decision.ml"], "decision")
        body, cases = boolean(report["decision"]["rows"])
        terms = [HEADER, body, spec, cases, law]
        claims = ("agrees", "law")
    source = ("\n\n".join(x.strip() for x in [imports, *terms] if x.strip()) + "\n").encode()
    negatives = dict(negative_programs(recall, source, program)) if is_recall else {}
    return source, claims, negatives, report, native


def prove(source, folder, jobs, *, is_recall=False, budget=4096,
          shared=None, progress=None, attempt=None):
    """Prove one module, or a decision or recall project given by its directory."""
    if jobs < 1:
        raise ValueError("expected positive jobs")
    reviewed = policy.reviewed()
    module = source if isinstance(source, module_project.Project) else None
    project = module.file if module else source
    if module and is_recall:
        raise ValueError("--recall needs a project directory")
    original = sources(project, is_recall, module)
    kind = "module" if module else "recall" if is_recall else "decision"
    package = None
    inputs = capture.inputs()
    snapshot = inputs.copy()
    if is_recall:
        for unit in (VERIFIED, RECALL):
            snapshot[unit.source] = original[unit.source.name]
    if folder is None:
        parent = capture.OUT / "proofs"
        parent.mkdir(parents=True, exist_ok=True)
        folder = Path(tempfile.mkdtemp(prefix="run-", dir=parent))
    else:
        folder.mkdir(parents=True, exist_ok=False)
    folder = folder.resolve()
    capture.write_snapshot(folder, {Path(name): text for name, text in original.items()})
    with tempfile.TemporaryDirectory(prefix="vox-project-") as scratch:
        root = Path(scratch).resolve()
        if shared is None:
            capture.write_snapshot(root, snapshot)
        else:
            shared.validate(inputs)
        try:
            if module:
                report, native = module.compile(root, original, inspector=shared, jobs=jobs)
                if shared is not None:
                    shared.validate(inputs)
                package = module.proof(original, report, budget)
                source = package.files["Lib.antt"]
                claims, negatives = tuple(package.targets), {}
            else:
                source, claims, negatives, report, native = assemble(root, original, is_recall)
        except subprocess.CalledProcessError as error:
            raise RuntimeError(error.stderr or str(error)) from error
    capture.publish(folder / "native.json", report)
    if attempt and (not package or negatives):
        raise ValueError("only a module can use an earlier replay")
    prior = attempt.lookup(package.files, claims) if attempt else None
    if progress:
        progress("reuse" if prior else "kernels")
    try:
        if prior:
            output, library = prior.stage(folder)
        else:
            output, library = replay.kernel_run(folder, source, jobs, claims, negatives,
                                                 modules=package.files if package else None)
    except (diagnostics.Issue, RuntimeError) as exc:
        if module:
            import module_feedback
            generated = module_feedback.support_error(module.file.name, package.files, folder)
            if generated:
                raise generated from exc
            if package.link:
                issue = package.link.locate(exc, folder, report)
            elif package.arithmetic and package.arithmetic.provider:
                # The two authored files have different wrappers.
                issue = exc
            else:
                law = project.with_suffix(".antt").name
                issue = user_program.locate(exc, law, folder, report)
            if issue is exc:
                issue = module_feedback.locate(module, package.files, folder, jobs) or exc
            if issue is not exc:
                raise issue from exc
        raise
    statements, deps = policy.checked_claims(output, claims, negatives)
    if module:
        package.audit(statements)
    elif is_recall:
        policy.exact("antt", recall.claims, {k: statements[k] for k in recall.claims})
    elif statements["agrees"] != AGREES:
        raise ValueError("unexpected type for the generated agreement")
    if (original != sources(project, is_recall, module)
            or any((folder / k).read_bytes() != v for k, v in original.items())
            or (package and any((folder / k).read_bytes() != v for k, v in package.files.items()))
            or inputs != capture.inputs() or policy.reviewed() != reviewed
            or (folder / "Lib.antt").read_bytes() != source
            or (folder / "log").read_bytes() != output.encode()
            or capture.identity(json.loads((folder / "native.json").read_bytes()))
            != capture.identity(report)):
        raise ValueError("inputs changed while proving this law")
    # Link only the objects whose own typed tree passed both kernels.
    for name, data in native.items():
        (folder / name).write_bytes(data)
    driver = capture.identity(capture.fingerprint(inputs))
    result = verdict(kind, folder, original, driver, native, report, source, library,
                     claims, statements, deps, output, package=package)
    # A directory left by a failed run has no result. Never reuse it.
    capture.publish(folder / "result.json", result)
    if attempt and not prior:
        attempt.remember(package.files, claims, output, library)
    return result


def verdict(kind, folder, original, driver, native, report, source, library,
            claims, statements, deps, output, *, package=None):
    result = dict(format="vox-law-1", project=kind,
                  directory=str(folder), sources=capture.fingerprint(original),
                  driver=driver,
                  native=capture.fingerprint(native), capture=capture.identity(report),
                  model=capture.digest(source), rattle=policy.RATTLE, library=library,
                  kernels=["new", "proved"], axioms=[], claims=claims, statements=statements,
                  dependencies=deps, binaries=output.splitlines()[:2])
    if package:
        result.update(package.fields(output))
        result.update(module_api.selections(report))
    return result


def prove_all(module, folder, jobs, *, budget=4096):
    """Prove a module and keep the evidence of its libraries beside its own."""
    result = prove(module, folder, jobs, budget=budget)
    proofs, folder = [result], Path(result["directory"])
    try:
        for unit, library in modules_below(module, result):
            proofs.append(prove(library, folder / LIBRARIES / unit, jobs, budget=budget))
        machine_link.agree(proofs)
    except BaseException:
        # Without its libraries this proof is only conditional.
        for name in ("result.json", *result["native"]):
            (folder / name).unlink()
        raise
    return result


def verify_all(module, folder):
    result = verify_module(module, folder, nested=True)
    proofs = [result]
    for unit, library in modules_below(module, result):
        proofs.append(verify_module(library, folder / LIBRARIES / unit))
    saved = folder / LIBRARIES
    if saved.exists() and sorted(p.name for p in saved.iterdir()) != sorted(result.get("proved", ())):
        raise ValueError("different set of library proofs")
    machine_link.agree(proofs)
    return result


def modules_below(module, result):
    units = {module_api.unit(p.file): p for p in module.closure}
    return [(unit, units[unit]) for unit in result.get("proved", ())]


def verify_module(module, folder, *, nested=False):
    """Check local integrity without running a compiler or prover."""
    policy.reviewed()
    project, only = module.file, module.only
    if project.suffix != ".ml" or not project.is_file():
        raise ValueError("provide the original OxCaml file with --module")
    if not folder.is_dir() or not (folder / "result.json").is_file():
        raise ValueError("expected a completed module proof directory")
    folder = folder.resolve()
    original = module.sources()
    actual = set()
    for f in folder.rglob("*"):
        if f.is_symlink():
            raise ValueError("unexpected link in module evidence")
        path = f.relative_to(folder)
        if f.is_file() and not (nested and path.parts[0] == LIBRARIES):
            actual.add(str(path))
    if not set(original) <= actual or any((folder / file).read_bytes() != v for file, v in original.items()):
        raise ValueError("edited OxCaml source, signature or AnTT law since proof")
    result = json.loads((folder / "result.json").read_bytes())
    report = json.loads((folder / "native.json").read_bytes())
    if (not isinstance(report, dict) or not isinstance(result, dict)
            or len(report.get("libraries", ())) != len(module.closure)
            or ("signature" in report) != ("source/" + project.name + "i" in original)
            or capture.identity(report) != result.get("capture")):
        raise ValueError("different captured module or signature")
    scope = report.get("selection", {})
    if (scope.get("request") != only or any(
                library.get("selection", {}).get("request") for library in report.get("libraries", ()))
            or only is not None and ([r["name"] for r in scope["roots"]] != [only]
                                     or only not in scope["included"])):
        raise ValueError("different function selection. Replay a partial proof with the same --only name")
    objects = module.objects(original, report)
    # Each finite case, machine proof path and copy of a bound in
    # a linear certificate occupies a line. This bounds reconstruction
    # even if the caller used a nondefault --cases limit.
    total = sum((folder / path).read_bytes().count(b"\n") for path in actual
                if path.endswith(".antt") and path not in original)
    package = module.proof(original, report, total)
    expected = {"result.json", "native.json", "log", *package.files, *objects, *original}
    if actual != expected:
        raise ValueError("different set of source or evidence files")
    if any((folder / filename).read_bytes() != data for filename, data in package.files.items()):
        raise ValueError("edited generated AnTT")
    native = {name: (folder / name).read_bytes() for name in objects}
    parallel_runtime.validate_objects(report, native)
    output = (folder / "log").read_bytes().decode()
    claims = list(package.targets)
    statements, deps = policy.checked_claims(output, claims, {})
    package.audit(statements)
    library = result.get("library")
    if not isinstance(library, str) or not re.fullmatch("[a-f0-9]{64}", library):
        raise ValueError("invalid pinned library identity")
    saved = verdict("module", folder, original, capture.input_identity(), native, report,
                    package.files["Lib.antt"], library, claims, statements, deps, output,
                    package=package)
    if result != saved:
        raise ValueError("stale source, object, tool input or proof report")
    return result
