"""A pure OxCaml file and the author's separate AnTT module."""
from pathlib import Path
import re

import derive
import diagnostics
import module_api


def main_module(laws):
    return b"mod Code\n" + laws if laws is not None else b"pub mod Code\n"


FILENAME = re.compile(r"[a-zA-Z][a-zA-Z0-9_]*\.ml")


def source(file, overrides=None, *, laws=False, partial=False):
    if not FILENAME.fullmatch(file.name):
        raise ValueError("expected a simple OxCaml filename, for example shapes.ml")
    files = {}
    suffixes = (".ml", ".mli", ".antt") if laws else (".ml", ".mli")
    for suffix in suffixes:
        path = file.with_suffix(suffix)
        name = "source/" + path.name
        if overrides and path in overrides:
            files[name] = overrides[path]
        elif (not partial and path == file) or path.is_symlink() or path.exists():
            files[name] = path.read_bytes()
    return files


def requests(laws):
    # A convention for selecting declarations to present to the kernels.
    # The actual statement comes exclusively from the checked object.
    for line, text in enumerate(laws.splitlines(), 1):
        match = re.match(r"^\s*(?:pub\s+)?((law|proof)_([a-zA-Z][a-zA-Z0-9_]*))\s+:(?:\s|$)", text)
        if match:
            span = [[line, len(text[:i].encode())] for i in match.span(1)]
            yield (*match.groups(), span)


def companion(file, overrides=None):
    law = file.with_suffix(".antt")
    if overrides and law in overrides:
        return overrides[law].decode()
    return law.read_text() if law.is_file() and not law.is_symlink() else ""


def manual(companion):
    """Names only. The kernels and statement audit still have to check the proof."""
    return {fn for _, kind, fn, _ in requests(companion) if kind == "proof"}


def targets(name, laws, report, *, allow_empty=False, generated=None):
    public = module_api.declarations(Path(name).with_suffix(".ml").name, report)
    exported = {d["name"] for d in public if d["kind"] == "function" and d.get("public", True)}
    result = derive.targets(public) if generated is None else generated.copy()
    names = {fn: key for key, fn in result.items()} if generated is not None else {}
    found = False
    for claim, kind, function, span in requests((laws or b"").decode()):
        if kind == "proof" and function not in names:
            raise diagnostics.Issue(name, span, "V301", "contract",
                                    f"no generated obligation for {function} in this module")
        if claim in result or function not in exported:
            raise diagnostics.Issue(name, span, "V301", "contract",
                                    f"expected one {kind} for exported function {function}")
        if kind == "proof":
            # Replace only the derivation. The generated obligation
            # stays in Code and the auditor demands that precise type.
            del result[names[function]]
        result[claim] = function
        found = True
    for claim, problem in module_api.required(name, report):
        if claim not in result:
            raise problem
    if laws is not None and not found:
        choice = "law_function or proof_function" if generated is not None else "law_function"
        raise ValueError(f"write at least one {choice} : ... in {name} naming an exported function")
    if not result and not allow_empty:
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


def exact(name, function, statement, namespace="Code"):
    # An extra premise could make a proof vacuous even if its conclusion names our goal.
    if statement != f'"vox.{namespace}.Goal_{function}"':
        raise ValueError(f"{name} must have exactly the generated type Code.Goal_{function}")


def audit(targets, statements, conditions=None, *, namespace="Code"):
    contracts = (conditions or {}).get("contracts", {})
    sites = (conditions or {}).get("callSites", {})
    for claim, fn in targets.items():
        if claim.startswith("proof_"):
            exact(claim, fn, statements[claim], namespace)
            continue
        body = conclusion(statements[claim])
        symbol = fn if "." in fn else namespace + "." + fn
        if claim.startswith("Code.calls_"):
            if fn not in sites:
                raise ValueError(f"{claim} has no restricted calls")
            symbol = namespace + ".admit₀" + fn
        if not body.startswith('"std.Path.◌≡◌" ') or f'"vox.{symbol}"' not in body:
            raise ValueError(f"{claim} must conclude an equality mentioning the compiled {fn}")
        if claim.startswith("Code."):
            rules = contracts.get(fn, {})
            if claim.startswith("Code.contract_") and not rules:
                raise ValueError(f"missing result predicate for {fn}")
            if (not body.startswith('"std.Path.◌≡◌" {0} "std.Bool.Bool" ')
                    or not body.endswith(' "std.Bool.true"')):
                raise ValueError(f"{claim} must prove the declared result predicate")
            for key, rule in rules.items():
                if f'"vox.{namespace}.{rule["name"]}"' not in body:
                    raise ValueError(f"{claim} must include {key} {rule['name']}")
            if fn in sites and f'"vox.{namespace}.admit₀{fn}"' not in body:
                raise ValueError(f"{claim} must establish every call precondition")


def case_issues(implementation, row, reason, properties, *, standalone=False):
    if reason.startswith("note:"):
        return
    head = row.partition(" = Prim.simp ")[0]
    for d in properties:
        claim = derive.claim(d)
        if row.startswith(claim + " ") and (row.endswith(" = refl") or row != head):
            args = re.sub(r" \{A[₀-₉]+ = A[₀-₉]+\}", "",
                          head.removeprefix(claim).removesuffix(" = refl")).strip()
            goal = derive.application(d, [args])
            hint = f" Run vox model {implementation} --goal {d['name']} for the full goal." if standalone else ""
            if d.get("sites"):
                pairs = dict.fromkeys(f"{s['name']} requires {s['requires']}" for s in d["sites"])
                hint = " Check calls where " + ", ".join(pairs) + "." + hint
            yield diagnostics.Issue(
                *derive.marker(implementation, d), "V302", "proof",
                f"AnTT could not prove {goal} ≡ true. {reason}{hint}",
                prover="AnTT", goal=goal, function=d["name"])


def leading(text):
    """Count the module declarations that Vox puts before the author's proofs."""
    match = re.match(r"(?:(?:pub )?mod (?:Provider|Interface|Code)\n)*", text)
    return match[0].count("\n")


def local_issue(file, failure, added):
    span = [[max(1, line - added), col] for line, col in failure.span]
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
        issues.extend(case_issues(implementation, row, case[3], properties, standalone=True))
    lib = (folder / "Lib.antt").read_text()
    added = leading(lib)
    if isinstance(failure, diagnostics.Issue):
        issues.append(local_issue(file, failure, added))
    else:
        source = lib.split("\n")
        for m in re.finditer(r"^src/Lib\.antt:(\d+):(\d+): (.+)$", text, re.M):
            row, col = int(m[1]), int(m[2]) - 1
            if added < row <= len(source):
                span = [[row - added, len(source[row - 1][:i].encode())] for i in (col, col + 1)]
                issues.append(diagnostics.Issue(file, span, "V302", "proof", m[3], prover="AnTT"))
    if not issues:
        return failure
    first, *others = issues
    first.related = others
    return first
