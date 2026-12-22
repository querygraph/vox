"""Exercise the installed checker with the complete Guide workbook."""
from pathlib import Path
import subprocess
import sys
import tempfile
import time

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from programs.check import Project
from workbook.assemble import assemble, SOURCES, USING

EXPECTED = dict(functions=201, direct=161, generated=138, proofs=10, laws=24)
OUTPUT = """3 level 0 fan false lamp false
1 level 29 fan false lamp false
8 level 30 fan true lamp true
"""
TARGETS = [Path(name).name + ".ml" for name in SOURCES]
AFFECTED = ["fan.ml", "lamp.ml", "wire.ml"]


def validate(summary, changed):
    targets = summary["targets"]
    built = [row["file"] for row in targets if not row["reused"]]
    if (summary["format"] != "vox-check-summary-1" or summary["counts"] != EXPECTED
            or [row["file"] for row in targets] != TARGETS or built != changed):
        raise ValueError(f"unexpected selection {built}, counts {summary['counts']}")
    return targets


def check(p, changed):
    start = time.monotonic()
    summary = p.vox("check", ".", "--summary", "-j", p.jobs, timeout=None)
    targets = validate(summary, changed)
    print(len(targets), "targets,", len(changed), "built,", len(targets) - len(changed), "reused,",
          round(time.monotonic() - start, 3), "seconds", flush=True)
    return targets


def audit(p, targets):
    # Compare the compact display with the detailed report and
    # independently verified evidence. Check the authorship of each
    # claim against its source, including mixed hand and generated cases.
    reports = p.vox("check", ".", "-j", p.jobs, timeout=None)
    verified = p.vox("verify", "--project", ".", timeout=None)
    if verified["directory"] != reports["project"]["directory"]:
        raise ValueError("checking selected a different project from offline verification")
    for row, report in zip(targets, reports["checks"], strict=True):
        client = report["files"][-1]
        proof = report["evidence"]
        functions = client["functions"]
        name = row["file"]
        direct = [fn for fn in functions if fn["claims"]]
        items = [item for fn in direct for item in fn["claims"]]
        kinds = [c["kind"] for c in items]
        counts = dict(functions=len(functions), direct=len(direct),
                      generated=sum(k not in ("law", "proof") for k in kinds),
                      proofs=kinds.count("proof"), laws=kinds.count("law"))
        provider = USING.get(Path(name).stem)
        if (row["file"] != client["file"] or client["role"] != "client"
                or row.get("using") != ([provider + ".ml"] if provider else None)
                or row["counts"] != counts or not report["reused"]
                or row["without"] != [f["name"] for f in functions if not f["claims"]]
                or row["key"] != report["key"] or row["key"] != verified["modules"][name]["key"]
                or proof["kernels"] != ["new", "proved"] or proof["axioms"]):
            raise ValueError("incorrect summary for " + name)
        for item in items:
            if item["kind"] in ("law", "proof"):
                file = (p.root / name).with_suffix(".antt")
                line = file.read_text().splitlines()[item["span"][0][0] - 1]
                if item["file"] != file.name or item["claim"].split(".")[-1] not in line:
                    raise ValueError("misplaced hand proof " + item["claim"])
    print("Confirmed target counts, hand proofs and offline evidence.", flush=True)
    return verified


def native(p, verified):
    link = Path(verified["directory"]) / "link.args0"
    subprocess.run(["ocamlopt.opt", "-O3", "-args0", link, "main.ml", "-o", "run"],
                   cwd=p.root, env=p.env, check=True)
    for capacity in (1, 2, 4, 8):
        env = dict(p.env, LEANOX_MAX_DOMAINS=str(capacity))
        out = subprocess.check_output(["./run"], cwd=p.root, env=env, text=True, timeout=60)
        if out != OUTPUT:
            raise ValueError(out)
    print("Native caller passed at 1, 2, 4 and 8 domains.", flush=True)


def run(p):
    baseline = check(p, TARGETS)
    verified = audit(p, baseline)
    native(p, verified)
    wire = p.root / "wire.antt"
    initial = wire.read_text()
    try:
        wire.write_text(initial + "\n-- A maintenance note in the shared proof.\n")
        check(p, AFFECTED)
        edited = p.vox("verify", "--project", ".", timeout=None)
        if edited["directory"] == verified["directory"] or edited["native"] != verified["native"]:
            raise ValueError("the proof must change the selection and preserve native code")
        # A hole in the same companion must prevent success, even
        # when warm and even when only a short summary was requested.
        wire.write_text(initial.replace("law_level true = refl", "law_level true = ?"))
        failure = p.vox("check", ".", "--summary", "-j", p.jobs, status=1, timeout=None)
        if failure.get("diagnostics", [failure])[0]["code"] != "V302" or failure.get("proof"):
            raise ValueError("expected an incomplete hand proof")
    finally:
        wire.write_text(initial)
    restored = check(p, [])
    if restored != [dict(row, reused=True) for row in baseline]:
        raise ValueError("expected the original modules after restoring the proof")
    if p.vox("verify", "--project", ".", timeout=None) != verified:
        raise ValueError("the original project was not reused")
    print("Incomplete proof refused. Original selection restored.", flush=True)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-workbook-") as tmp:
        root = Path(tmp) / "book"
        assemble(root)
        run(Project(root, sys.argv[1]))
