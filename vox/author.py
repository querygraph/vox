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
import lower
import model
import module_api
import module_build
import policy
from recall import check_probe
import replay
import schedules
import tables
import user_program
from units import RECALL, RECALL_TEST, VERIFIED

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


def sources(project, is_recall):
    if project.suffix == ".ml" and not project.is_dir():
        if is_recall:
            raise ValueError("--recall needs a project directory")
        law = project.with_suffix(".antt")
        # Keep user input separate from Code.antt and Lib.antt, including on macOS.
        files = user_program.source(project)
        if law.is_symlink() or law.exists():
            files["source/" + law.name] = law.read_bytes()
        return files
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


def prove(project, folder, jobs, *, is_recall=False, budget=4096):
    if jobs < 1:
        raise ValueError("expected positive jobs")
    reviewed = policy.reviewed()
    original = sources(project, is_recall)
    module = project.suffix == ".ml" and not project.is_dir()
    kind = "module" if module else "recall" if is_recall else "decision"
    code = targets = None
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
        capture.write_snapshot(root, snapshot)
        try:
            if module:
                code, report, native = user_program.translate(
                    root, project.name, original, budget)
                law = project.with_suffix(".antt").name
                text = original.get("source/" + law)
                targets = user_program.targets(law, text, report)
                source = user_program.main_module(text)
                claims, negatives = tuple(targets), {}
            else:
                source, claims, negatives, report, native = assemble(root, original, is_recall)
        except subprocess.CalledProcessError as error:
            raise RuntimeError(error.stderr or str(error)) from error
    capture.publish(folder / "native.json", report)
    try:
        output, library = replay.kernel_run(folder, source, jobs, claims, negatives, code=code)
    except (diagnostics.Issue, RuntimeError) as exc:
        if module:
            issue = user_program.locate(exc, law, folder, report)
            if issue is not exc:
                raise issue from exc
        raise
    statements, deps = policy.checked_claims(output, claims, negatives)
    if module:
        user_program.audit(targets, statements)
    elif is_recall:
        policy.exact("antt", recall.claims, {k: statements[k] for k in recall.claims})
    elif statements["agrees"] != AGREES:
        raise ValueError("unexpected type for the generated agreement")
    if (original != sources(project, is_recall)
            or any((folder / k).read_bytes() != v for k, v in original.items())
            or (code is not None and (folder / "Code.antt").read_bytes() != code)
            or inputs != capture.inputs() or policy.reviewed() != reviewed
            or (folder / "Lib.antt").read_bytes() != source
            or (folder / "log").read_bytes() != output.encode()
            or capture.identity(json.loads((folder / "native.json").read_bytes()))
            != capture.identity(report)):
        raise ValueError("inputs changed while proving this law")
    # Link only the objects whose own typed tree passed both kernels.
    for name, data in native.items():
        (folder / name).write_bytes(data)
    result = verdict(kind, folder, original, inputs, native, report, source, library,
                     claims, statements, deps, output, code=code, targets=targets)
    # A directory left by a failed run has no result. Never reuse it.
    capture.publish(folder / "result.json", result)
    return result


def verdict(kind, folder, original, inputs, native, report, source, library,
            claims, statements, deps, output, *, code=None, targets=None):
    module = kind == "module"
    result = dict(format="vox-module-1" if module else "vox-law-1", project=kind,
                  directory=str(folder), sources=capture.fingerprint(original),
                  driver=capture.identity(capture.fingerprint(inputs)),
                  native=capture.fingerprint(native), capture=capture.identity(report),
                  model=capture.digest(source), rattle=policy.RATTLE, library=library,
                  kernels=["new", "proved"], axioms=[], claims=claims, statements=statements,
                  dependencies=deps, binaries=output.splitlines()[:2])
    if module:
        result.update(code=capture.digest(code), targets=targets, log=capture.digest(output.encode()))
    return result


def verify_module(project, folder):
    """Check saved work against local inputs without invoking any toolchain.

    As for library evidence this is an integrity check on a trusted
    host. It does not authenticate a verdict from someone else.
    """
    policy.reviewed()
    if project.suffix != ".ml" or not project.is_file():
        raise ValueError("provide the original OxCaml file with --module")
    if not folder.is_dir() or not (folder / "result.json").is_file():
        raise ValueError("expected a completed module proof directory")
    folder = folder.resolve()
    original = sources(project, False)
    explicit = "source/" + project.name + "i" in original
    objects = set(module_build.objects(project.name, explicit))
    expected = {"result.json", "native.json", "log", "Code.antt", "Lib.antt", *objects, *original}
    actual = set()
    for f in folder.rglob("*"):
        if f.is_symlink():
            raise ValueError("unexpected link in module evidence")
        if f.is_file():
            actual.add(str(f.relative_to(folder)))
    if actual != expected:
        raise ValueError("different set of source or evidence files")
    if any((folder / file).read_bytes() != value for file, value in original.items()):
        raise ValueError("edited OxCaml source or AnTT law since proof")
    result = json.loads((folder / "result.json").read_bytes())
    report = json.loads((folder / "native.json").read_bytes())
    native = {name: (folder / name).read_bytes() for name in objects}
    log = (folder / "log").read_bytes()
    code = (folder / "Code.antt").read_bytes()
    law = project.with_suffix(".antt").name
    text = original.get("source/" + law)
    if ("signature" in report) != explicit:
        raise ValueError("typed signature does not match source files")
    declarations = module_api.declarations(project.name, report)
    targets = user_program.targets(law, text, report)
    source = user_program.main_module(text)
    if ((folder / "Lib.antt").read_bytes() != source
            or code != lower.render(project.name, declarations, code.count(b"\n"))):
        raise ValueError("edited generated AnTT")
    output = log.decode()
    claims = list(targets)
    statements, deps = policy.checked_claims(output, claims, {})
    user_program.audit(targets, statements)
    library = result.get("library")
    if not isinstance(library, str) or not re.fullmatch("[a-f0-9]{64}", library):
        raise ValueError("invalid pinned library identity")
    saved = verdict("module", folder, original, capture.inputs(), native, report, source, library,
                    claims, statements, deps, output, code=code, targets=targets)
    if result != saved:
        raise ValueError("stale source, object, tool input or proof report")
    return result
