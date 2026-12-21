"""Compare proof inputs and kernel statements with the reviewed contract.

The lock is part of the trusted base. It is reviewed in version control.
A replay can read that file but cannot refresh it.
"""
import json
import os
from pathlib import Path
import re

from capture import TOOLS, digest
from operands import CORE_CHANGES

LOCK = TOOLS / "contracts.lock.json"
LEAN_COMMIT = "8ace68f13a4e75a6379035dc8cb6366221ca8c1d"
LEAN_AXIOMS = {"propext", "Quot.sound", "Classical.choice"}
LEAN_CLAIMS = ("count_ok", "range_ok", "partition")
RATTLE = "3237c1496bb7566637d2bacf51c67d8c984d4e56"


def proof_inputs():
    files = {str(p): digest(p.read_bytes()) for p in (
        Path("lean-toolchain"), Path("proofs/Scheduler.lean"),
        TOOLS / "contracts.py", TOOLS / "contracts.json", TOOLS / "antt.sh",
        TOOLS / "portable.json",
        TOOLS / "choices.py", TOOLS / "first.py", TOOLS / "ranked.py", TOOLS / "snapshot.py",
        TOOLS / "batch.py", TOOLS / "queries.py",
        TOOLS / "tables.py", TOOLS / "operands.py", Path("examples/typesec/policy.json"),
        *TOOLS.glob("check.*.in"), *(TOOLS / "proofs").glob("*.antt"))}

    client = Path(os.environ.get("VOX_AUROX", "aurox"))
    files["aurox/vox.json"] = digest((client / "vox.json").read_bytes())
    return files


def reviewed():
    policy = json.loads(LOCK.read_bytes())
    current = proof_inputs()
    expected = policy["sources"]
    changed = sorted(k for k in current.keys() | expected.keys() if current.get(k) != expected.get(k))
    if changed:
        raise ValueError("unreviewed proof or contract change in " + ", ".join(changed))
    if (policy["rattle"] != RATTLE or policy["lean"] != LEAN_COMMIT
            or policy["leanAxioms"] != sorted(LEAN_AXIOMS)):
        raise ValueError("unreviewed prover policy")
    return policy


def exact(backend, claims, statements):
    allowed = reviewed()["statements"][backend]
    if set(statements) != set(claims):
        raise ValueError(f"incomplete {backend} statement audit")
    for name, statement in statements.items():
        if allowed.get(name) != statement:
            raise ValueError(f"unreviewed {backend} statement {name}")
    return statements


def unique(pairs, what):
    values = {}
    for name, statement in pairs:
        if name in values:
            raise ValueError(f"duplicate {what} {name}")
        values[name] = statement
    return values


def lean_statements(output):
    # #check @... with fullNames. Lean wraps large types on indented lines.
    return unique(((name, " ".join(body.split())) for name, body in
                   re.findall(r"^Vox\.(\w+) : (.*(?:\n [^\n]*)*)", output, re.M)),
                  "Lean statement")


def audit_lean(output):
    pairs = re.findall(r"^'Vox\.(\w+)' depends on axioms: \[([^\]]*)\]$", output, re.M)
    axioms = {}
    for name, names in unique(pairs, "Lean audit").items():
        actual = set(names.split(", "))
        if not actual <= LEAN_AXIOMS:
            raise ValueError(f"unexpected axioms {actual - LEAN_AXIOMS}")
        axioms[name] = sorted(actual)
    if set(axioms) != set(LEAN_CLAIMS):
        raise ValueError("incomplete Lean axiom audit")
    return axioms


def antt_statements(output):
    # Each --show emits the name and its elaborated type on one line,
    # immediately followed by the trust summary of that very declaration.
    matches = re.findall(
        r'^"vox\.((?:\w+\.)*\w+)" : (.+)\n-- it rests on (\d+) other items?; '
        r'items that took an answer from native code: 0; axioms: none$', output, re.M)
    statements = unique(((name, body) for name, body, _ in matches), "AnTT statement")
    return statements, {name: int(n) for name, _, n in matches}


def audit_antt(output, claims, negatives):
    statements, closure = checked_claims(output, claims, negatives)
    return exact("antt", claims, statements), closure


def checked_claims(output, claims, negatives):
    """Audit execution and trust summaries. The caller owns the statement policy."""
    _, marker, rest = output.partition("----- Vox kernel replay -----\n")
    if not marker:
        raise ValueError("missing AnTT replay")
    for line in output.splitlines():
        if "warning:" in line:
            raise ValueError("AnTT warning during replay. " + line)
    for name in ["hole", "axiom", *negatives]:
        if output.splitlines().count("rejected " + name) != 1:
            raise ValueError("missing AnTT rejection for " + name)
    required = [f"refused {kernel} {name}" for name in CORE_CHANGES if name in claims
                for kernel in ("new", "proved")]
    if re.findall(r"^refused .+$", output, re.M) != required:
        raise ValueError("missing or unexpected independent kernel rejection")
    return checked_types(rest, claims)


def audit_kernels(rest, claims):
    statements, closure = checked_types(rest, claims)
    return exact("antt", claims, statements), closure


def checked_types(rest, claims):
    """Check a double replay, including every transitive trust summary."""
    if re.findall(r"^kernel: (\w+)$", rest, re.M) != ["new", "proved"]:
        raise ValueError("missing AnTT kernel")
    trusted = "native extensions enabled: none; items that took an answer from native code: 0"
    if (rest.count(trusted) != 1 or not rest.endswith("\npassed\n")
            or rest.count("-- it rests on ") != len(claims)
            or rest.count("not checked: 0 files with statements alone, 0 second files") != 2):
        raise ValueError("unexpected AnTT trust report")
    statements, closure = antt_statements(rest)
    if set(statements) != set(claims):
        raise ValueError("incomplete kernel statement report")
    return statements, closure
