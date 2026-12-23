"""Recover source goals from a rejected AnTT project.

The normal check on a directory counts holes. Ask AnTT to print
them only after rejection. The diagnostic elaboration never returns
a proof, shares a cache, or alters the log of the failed verification.
"""
import re
import subprocess

from diagnostics import Issue, START
import replay
import user_program

GOALS = """set -eu
root=$(mktemp -d)
trap 'rm -r -- "$root"' EXIT
cd "$root"
tar xf -
echo '{"name":"vox","mounts":{"std":"antt/lib"}}' >antt-project.json
"$1" check --no-cache --goals -j "$2" src
"""


def positions(row, line, col, length=1):
    return [[line, len(row[:i].encode())] for i in (col, col + length)]


def companions(module, modules):
    client = module.file.with_suffix(".antt").name
    # The launcher prepends module declarations except to Proof.antt.
    # A linked caller may have no laws of its own, so ask for the link.
    if "Link.antt" in modules:
        names = {"Proof.antt": client, "Link/Provider.antt": module.provider.with_suffix(".antt").name}
    elif "Provider.antt" in modules:
        names = {"Lib.antt": client, "Provider.antt": module.provider.with_suffix(".antt").name}
    else:
        names = {"Lib.antt": client}
    return {path: (file, 0 if path == "Proof.antt" else user_program.leading(modules[path].decode()))
            for path, file in names.items() if path in modules}


def holes(modules, names, jobs):
    checkout, command, frontend, _ = replay.antt_tools()
    payload, _ = replay.bundle(checkout, {"src/" + k: v for k, v in modules.items()})
    # AnTT writes all goals to stdout. Docker forwards stderr
    # separately and may deliver progress between lines of a goal.
    run = subprocess.run([*command, "sh", "-c", GOALS, "vox", frontend, str(jobs)],
                         input=payload, capture_output=True)
    if run.returncode != 1:
        return
    text = run.stdout.decode(errors="replace")
    pattern = r"^src/(\S+\.antt):(\d+):(\d+): (goal .+(?:\n[ \t].*)*)"
    for m in re.finditer(pattern, text, re.M):
        name, row, column, goal = m.groups()
        if name not in names:
            continue
        file, added = names[name]
        row, start = int(row), int(column) - 1
        lines = modules[name].decode().split("\n")
        if added < row <= len(lines) and start >= 0:
            span = positions(lines[row - 1], row - added, start)
            yield Issue(file, span, "V302", "proof", "Unfinished AnTT " + goal,
                        goal=goal, prover="AnTT")


def axiom(modules, names, qualified):
    owner, _, name = qualified.rpartition(".")
    module = owner.removeprefix("vox.").replace(".", "/") + ".antt"
    if owner == "vox":
        module = "Lib.antt"
    if module not in names or module not in modules:
        return
    file, added = names[module]
    span = START
    for i, row in enumerate(modules[module].decode().split("\n")[added:], 1):
        m = re.match(r"^\s*(?:pub\s+)?axiom\s+(" + re.escape(name) + r")\s*:", row)
        if m:
            span = positions(row, i, m.start(1), len(name))
            break
    return Issue(file, span, "V301", "contract", f"Vox requires a proof of {name} and rejects axioms")


def elaboration_error(folder):
    """Only inspect a failed positive elaboration, never a negative control."""
    log = folder / "log"
    if not log.is_file():
        return ""
    _, entered, text = log.read_text(errors="replace").partition("----- Vox elaboration -----\n")
    if not entered or "----- Vox elaborated -----" in text:
        return ""
    return text


def support_error(file, modules, folder):
    """A rejected support module can make every downstream goal unavailable."""
    pattern = r"^src/(Code/[^\s/]+\.antt):(\d+):(\d+): (.+)$"
    for match in re.finditer(pattern, elaboration_error(folder), re.M):
        name, line, column, reason = match.groups()
        if name not in modules or reason.startswith(("note:", "DependsOnUnadmitted:")):
            continue
        site = f"{name}:{line}:{column}"
        return Issue(file, START, "V501", "tool", f"AnTT rejected generated code at {site}. {reason}",
                     prover="AnTT", generated=dict(path=name, line=int(line), column=int(column)))


def locate(module, modules, folder, jobs):
    text = elaboration_error(folder)
    if not text:
        return
    names = companions(module, modules)
    if re.search(r"^src/\S+\.antt: .* [1-9]\d* with holes", text, re.M):
        issues = list(holes(modules, names, jobs))
        if issues:
            issues[0].related = issues[1:]
            return issues[0]
    rejected = re.search(r"^antt-project\.json: axiom: (vox\.\S+)$", text, re.M)
    if rejected:
        return axiom(modules, names, rejected[1])
    if "Provider.antt" in modules:
        for case in re.finditer(r"^src/(\S+\.antt):(\d+):(\d+): (.+)$", text, re.M):
            where, line, col, reason = case.groups()
            if where not in names or "was not checked" in reason:
                continue
            file, added = names[where]
            rows = modules[where].decode().splitlines()
            n = int(line)
            if added < n <= len(rows):
                span = positions(rows[n - 1], n - added, int(col) - 1)
                return Issue(file, span, "V302", "proof", reason, prover="AnTT")
