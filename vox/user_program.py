"""A pure OxCaml file and the author's separate AnTT module."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

import capture
import derive
import diagnostics
import lower
from units import import_digests

READER = "vox/inspect.bc"
EXTENSIONS = (".cmi", ".cmx", ".o", ".cmt")


def main_module(laws):
    return b"mod Code\n" + laws if laws is not None else b"pub mod Code\n"


def source(file):
    if not re.fullmatch(r"[a-zA-Z][a-zA-Z0-9_]*\.ml", file.name):
        raise ValueError("expected a simple OxCaml filename, for example shapes.ml")
    if file.with_suffix(".mli").exists():
        raise ValueError("this command checks a standalone .ml file with its inferred interface")
    return file.read_bytes()


def compile_unit(root, name, contents, kind):
    """Build the object and CMT together, away from any existing interface."""
    capture.build_targets(root, [READER], quiet=True)
    work = root / "client"
    work.mkdir()
    file = work / name
    file.write_bytes(contents)
    compiler = shutil.which("ocamlopt.opt")
    if not compiler:
        raise ValueError("expected ocamlopt.opt from the 5.4.0+ox switch")
    compiler = Path(compiler).resolve()
    env = os.environ.copy()
    env.pop("OCAMLPARAM", None)
    version = subprocess.check_output([compiler, "-version"], env=env, text=True).strip()
    if version != "5.4.0+ox":
        raise ValueError(f"expected OxCaml 5.4.0+ox, got {version}")
    digest = capture.digest(compiler.read_bytes())
    command = [str(compiler), "-O3", "-bin-annot", "-c", name]
    result = subprocess.run(command, cwd=work, capture_output=True, env=env, text=True)
    if result.returncode:
        raise diagnostics.typing(name, result.stderr)
    inspector = root / "_build/default" / READER
    cmt = file.with_suffix(".cmt")
    report = subprocess.run([inspector, kind, file, cmt], cwd=work, capture_output=True, text=True)
    if report.returncode:
        raise diagnostics.unsupported(name, report.stderr)
    data = json.loads(report.stdout)
    if (data["argv"] != command or capture.digest(compiler.read_bytes()) != digest
            or file.read_bytes() != contents):
        raise ValueError("changed compiler, invocation or source")
    data["compiler"] = dict(version=version, sha256=digest)
    stdlib = Path(subprocess.check_output([compiler, "-where"], env=env, text=True).strip())
    data["interfaces"] = import_digests(inspector, data, [stdlib], self_cmi=file.with_suffix(".cmi"))
    native = {p.name: p.read_bytes() for p in (file.with_suffix(ext) for ext in EXTENSIONS)}
    return data, native


def translate(root, name, text, budget):
    report, native = compile_unit(root, name, text, "module")
    code = lower.render(name, report["declarations"], budget)
    return code, report, native


def model(file, budget):
    inputs = capture.inputs()
    contents = source(file)
    with tempfile.TemporaryDirectory(prefix="vox-model-") as scratch:
        root = Path(scratch).resolve()
        capture.write_snapshot(root, inputs)
        try:
            code, report, _ = translate(root, file.name, contents, budget)
        except subprocess.CalledProcessError as error:
            raise RuntimeError(error.stderr or str(error)) from error
    if contents != source(file) or inputs != capture.inputs():
        raise ValueError("changed model inputs")
    return dict(proof=False, code=code.decode(), capture=report, automatic=derive.targets(report["declarations"]))


def targets(name, laws, report):
    exported = {d["name"] for d in report["declarations"] if d["kind"] == "function"}
    result = derive.targets(report["declarations"])
    automatic = len(result)
    # A convention for selecting declarations to present to the kernels.
    # The actual statement comes exclusively from the checked object.
    for line, text in enumerate((laws or b"").decode().splitlines(), 1):
        match = re.match(r"^\s*(law_([a-zA-Z][a-zA-Z0-9_]*))\s+:(?:\s|$)", text)
        if not match:
            continue
        claim, function = match.groups()
        if claim in result or function not in exported:
            raise diagnostics.Issue(name, [[line, match.start(1)], [line, match.end(1)]],
                                    "V301", "contract", f"expected one law for exported function {function}")
        result[claim] = function
    if laws is not None and len(result) == automatic:
        raise ValueError(f"write at least one law_function : ... in {name} naming an exported function")
    if not result:
        raise ValueError(f"mark a Boolean property with [@@vox.check] or write a law in {name}")
    return result


def conclusion(statement):
    """Drop outer products only. An occurrence in a premise cannot suffice."""
    start, depth = 0, 0
    for token in re.finditer(r'"[^"]*"|[(){}→]', statement):
        symbol = token[0]
        if symbol in ("(", "{"):
            depth += 1
        elif symbol in (")", "}"):
            depth -= 1
        elif symbol == "→" and depth == 0:
            start = token.end()
        if depth < 0:
            raise ValueError("malformed AnTT statement")
    if depth:
        raise ValueError("incomplete AnTT statement")
    return statement[start:].strip()


def audit(targets, statements):
    for claim, fn in targets.items():
        body = conclusion(statements[claim])
        if not body.startswith('"std.Path.◌≡◌" ') or f'"vox.Code.{fn}"' not in body:
            raise ValueError(f"{claim} must conclude an equality mentioning the compiled {fn}")


def local_issue(file, failure):
    # One leading module declaration precedes the user file.
    span = [[max(1, line - 1), col] for line, col in failure.span]
    return diagnostics.Issue(file, span, failure.code, failure.category,
                             failure.message, **failure.detail)


def locate(failure, file, folder, report):
    """Report a broken automatic case before any downstream failure."""
    log = folder / "log"
    if not log.is_file():
        return failure
    _, entered, text = log.read_text(errors="replace").partition("----- Vox elaboration -----\n")
    if not entered or "----- Vox elaborated -----" in text:
        return failure
    issues = []
    generated = (folder / "Code.antt").read_text().split("\n")
    for case in re.finditer(r"^src/Code\.antt:(\d+):(\d+): (.+)$", text, re.M):
        line = int(case[1])
        if not 1 <= line <= len(generated):
            continue
        row = generated[line - 1]
        for d in derive.marked(report["declarations"]):
            if row.startswith(f"check_{d['name']} ") and row.endswith(" = refl"):
                goal = row.removeprefix("check_").removesuffix(" = refl")
                issues.append(diagnostics.Issue(
                    Path(file).with_suffix(".ml"), d["check"], "V302", "proof",
                    f"AnTT could not prove {goal} ≡ true. {case[3]}", prover="AnTT", goal=goal))
    if isinstance(failure, diagnostics.Issue):
        issues.append(local_issue(file, failure))
    else:
        source = (folder / "Lib.antt").read_text().split("\n")
        for m in re.finditer(r"^src/Lib\.antt:(\d+):(\d+): (.+)$", text, re.M):
            line, col = int(m[1]) - 1, int(m[2]) - 1
            if 1 <= line < len(source):
                span = [[line, len(source[line][:i].encode())] for i in (col, col + 1)]
                issues.append(diagnostics.Issue(file, span, "V302", "proof", m[3], prover="AnTT"))
    if not issues:
        return failure
    first, *others = issues
    first.related = others
    return first
