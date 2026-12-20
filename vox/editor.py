"""Typed diagnostics on disk files and unsaved buffers. Never publish evidence."""
import os
from pathlib import Path
import subprocess
import tempfile

from capture import inputs, write_snapshot, build
from diagnostics import Issue, START, typing
import examples
import first
import batch
import ranked
import queries
import snapshot as publication
import decision
import model
from units import PARALLEL, APP_PARALLEL, EDITOR_RULES as RULES, VERIFIED, RECALL, FIRST, RANKED, SNAPSHOT, QUERIES
import tables
import workspace


def project():
    return Path(os.environ.get("VOX_AUROX", ".")).resolve()


def relative(source):
    if "VOX_AUROX" in os.environ and source.parts[:1] == ("aurox",):
        return Path(*source.parts[1:])
    return source


def logical(file):
    # Do not resolve the last component. Aurox uses a source symlink
    # in a development checkout.
    path = Path(file)
    here = project()
    if not path.is_absolute():
        path = here / path
    local = path.absolute().relative_to(here)
    return Path("aurox") / local if "VOX_AUROX" in os.environ else local


def replay_case(snapshot, source, text, error):
    if source not in (PARALLEL.source, APP_PARALLEL.source):
        raise ValueError("native replay requires a scheduler arithmetic example")
    # The probe is built only on explicit request. Materialize exactly the
    # buffer whose typed tree produced the witness as its scheduler input.
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        write_snapshot(root, {**snapshot, PARALLEL.source: text.encode()})
        try:
            build(root, tools=True, quiet=True)
        except subprocess.CalledProcessError as e:
            raise typing(source, e.stderr or e.stdout) from None
        data, _ = PARALLEL.capture(root, "parallel")
        result = model.counterexample(data, root / "_build/default/vox/probe.exe", str(source))
        if (not result or result.code != error.code or result.span != error.span
                or result.detail["inputs"] != error.detail["inputs"]):
            raise RuntimeError("native build did not reproduce the typed obligation")
        return result


def diagnose(source, *, text=None, example=None, run=False, overlays=None, buffers=None):
    if source not in RULES:
        raise Issue(relative(source), START, "V201", "unsupported",
                    "no reviewed Vox bindings for this file. Run vox explain.")
    snapshot = inputs() if buffers is None else buffers.snapshot()
    for path, content in (overlays or {}).items():
        if path != source and path in RULES:
            snapshot[path] = content.encode()
    if text is None:
        text = snapshot[source].decode()
    if example:
        text = examples.apply(source, text, example)
    unit, kinds = RULES[source]
    try:
        reports = workspace.retype(snapshot, unit, kinds, text)
        error = tables.counterexample(reports[0]) if unit == VERIFIED else None
        if unit == FIRST:
            error = first.counterexample(reports[0]) or batch.counterexample(reports[0])
        if unit == SNAPSHOT:
            error = publication.counterexample(reports[0])
        if unit == QUERIES:
            error = queries.counterexample(reports[0])
        if unit == RANKED:
            error = ranked.counterexample(reports[0])
        if unit == RECALL:
            error = decision.counterexample(reports[0])
        if source.name == "parallel.ml":
            # Recheck the typed buffer first, even for a repeated edit.
            # Equal reports include the resolved expression trees, source
            # positions and target limits. Only the sample loop is reusable.
            report = reports[0]
            if buffers is None or run or buffers.passing_arithmetic != report:
                error = model.counterexample(report, file=str(source))
                if buffers is not None and error is None:
                    buffers.passing_arithmetic = report
            if error and run:
                error = replay_case(snapshot, source, text, error)
    except Issue as e:
        error = e
    if error:
        error.path = str(relative(Path(error.path)))
        if error.path != str(relative(source)):
            error = Issue(relative(source), START, error.code, error.category,
                          f"Cannot check this buffer while a dependency fails. {error}",
                          dependency=error.record())
    return text, error
