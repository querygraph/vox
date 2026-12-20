"""A pure OxCaml file and the author's separate AnTT module."""
from pathlib import Path
import re
import subprocess
import tempfile

import capture
import derive
import diagnostics
import lower
import module_api
import module_build


def main_module(laws):
    return b"mod Code\n" + laws if laws is not None else b"pub mod Code\n"


def source(file):
    if not re.fullmatch(r"[a-zA-Z][a-zA-Z0-9_]*\.ml", file.name):
        raise ValueError("expected a simple OxCaml filename, for example shapes.ml")
    files = {"source/" + file.name: file.read_bytes()}
    interface = file.with_suffix(".mli")
    if interface.is_symlink() or interface.exists():
        files["source/" + interface.name] = interface.read_bytes()
    return files


def translate(root, name, files, budget):
    key = "source/" + name
    report, native = module_build.Build(root).unit(name, files[key], signature=files.get(key + "i"))
    code = lower.render(name, module_api.declarations(name, report), budget)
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
    return dict(proof=False, code=code.decode(), capture=report, automatic=derive.targets(module_api.declarations(file.name, report)),
                required=[name for name, _ in module_api.required(file.with_suffix(".antt").name, report)])


def targets(name, laws, report):
    public = module_api.declarations(Path(name).with_suffix(".ml").name, report)
    exported = {d["name"] for d in public if d["kind"] == "function" and d.get("public", True)}
    result = derive.targets(public)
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
    for claim, problem in module_api.required(name, report):
        if claim not in result:
            raise problem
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
    implementation = Path(file).with_suffix(".ml")
    properties = derive.marked(module_api.declarations(implementation, report))
    for case in re.finditer(r"^src/Code\.antt:(\d+):(\d+): (.+)$", text, re.M):
        line = int(case[1])
        if not 1 <= line <= len(generated):
            continue
        row = generated[line - 1]
        for d in properties:
            if row.startswith(f"check_{d['name']} ") and row.endswith(" = refl"):
                goal = row.removeprefix("check_").removesuffix(" = refl")
                issues.append(diagnostics.Issue(
                    d.get("check_file", implementation), d["check"], "V302", "proof",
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
