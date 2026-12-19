"""Prove one user law over a native decision or the TypeSec client.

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
import model
import policy
from recall import check_probe
import replay
import schedules
import tables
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


def compile_decision(root, source):
    capture.build_targets(root, ["vox/inspect.exe"], quiet=True)
    file = root / "decision.ml"
    file.write_bytes(source)
    command = ["ocamlopt.opt", "-O3", "-bin-annot", "-c", file.name]
    result = subprocess.run(command, cwd=root, capture_output=True, text=True)
    if result.returncode:
        raise diagnostics.typing(file.name, result.stderr)
    inspector = root / "_build/default/vox/inspect.exe"
    cmt = file.with_suffix(".cmt")
    report = subprocess.run([inspector, "decision", file, cmt], cwd=root, capture_output=True, text=True)
    if report.returncode:
        raise diagnostics.unsupported(file.name, report.stderr)
    data = json.loads(report.stdout)
    if data["argv"][1:] != command[1:]:
        raise ValueError("expected this native invocation for decision.ml")
    return data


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
        report = compile_decision(root, data["decision.ml"])
        body, cases = boolean(report["decision"]["rows"])
        terms = [HEADER, body, spec, cases, law]
        claims = ("agrees", "law")
        for ext in (".cmi", ".cmx", ".o", ".cmt"):
            path = root / ("decision" + ext)
            native[path.name] = path.read_bytes()
    source = ("\n\n".join(x.strip() for x in [imports, *terms] if x.strip()) + "\n").encode()
    negatives = dict(negative_programs(recall, source, program)) if is_recall else {}
    return source, claims, negatives, report, native


def prove(project, folder, jobs, *, is_recall=False):
    if jobs < 1:
        raise ValueError("expected positive jobs")
    reviewed = policy.reviewed()
    original = sources(project, is_recall)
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
            source, claims, negatives, report, native = assemble(root, original, is_recall)
        except subprocess.CalledProcessError as error:
            raise RuntimeError(error.stderr or str(error)) from error
    capture.publish(folder / "native.json", report)
    output, library = replay.kernel_run(folder, source, jobs, claims, negatives)
    statements, deps = policy.checked_claims(output, claims, negatives)
    if is_recall:
        policy.exact("antt", recall.claims, {k: statements[k] for k in recall.claims})
    elif statements["agrees"] != AGREES:
        raise ValueError("unexpected type for the generated agreement")
    if (original != sources(project, is_recall) or original != sources(folder, is_recall)
            or inputs != capture.inputs() or policy.reviewed() != reviewed
            or (folder / "Lib.antt").read_bytes() != source
            or capture.identity(json.loads((folder / "native.json").read_bytes()))
            != capture.identity(report)):
        raise ValueError("inputs changed while proving this law")
    # Link only the objects whose own typed tree passed both kernels.
    for name, data in native.items():
        (folder / name).write_bytes(data)
    result = dict(format="vox-law-1", project="recall" if is_recall else "decision",
                  directory=str(folder), sources=capture.fingerprint(original),
                  driver=capture.identity(capture.fingerprint(inputs)),
                  native=capture.fingerprint(native), capture=capture.identity(report),
                  model=capture.digest(source), rattle=policy.RATTLE, library=library,
                  kernels=["new", "proved"], axioms=[], claims=claims, statements=statements,
                  dependencies=deps, binaries=output.splitlines()[:2])
    # A directory left by a failed run has no result. Never reuse it.
    capture.publish(folder / "result.json", result)
    return result
