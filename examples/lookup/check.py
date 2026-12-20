"""Follow the first lookup from a blank directory using the installed command."""
from pathlib import Path
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from programs.check import Project


def check(p):
    def report(*args, status=0):
        proc = subprocess.run(["vox", *args], cwd=p.root, env=p.env, timeout=180,
                              capture_output=True, text=True)
        if proc.returncode != status or (p.root / "unexpected-lean").exists():
            raise ValueError(f"unexpected {args} result {proc.returncode} {proc.stdout} {proc.stderr}")
        return proc.stderr if status else proc.stdout

    good = (HERE / "lookup.ml").read_text()
    if good.count("Iarray.get a i") != 2:
        raise ValueError("update the lookup exercise")
    predicate, body = good.split("\n\n")
    broken = body.replace("Iarray.get a i", "Iarray.get a 0")
    args = ["check", "lookup.ml", "-j", p.jobs]
    p.write("lookup.ml", broken)
    safe = report(*args)
    if "safety by Vox" not in safe or "Safety only." not in safe:
        raise ValueError("an in-bounds read alone does not specify the answer")

    p.write("lookup.ml", predicate + "\n\n" + broken)
    p.write("lookup.mli", (HERE / "lookup.mli").read_text())
    hint = report(*args, status=1)
    replay = ["diagnose", "--module", "lookup.ml", "--run"]
    if ("V110" not in hint or "[: 0; 1 :]" not in hint or "i = 1" not in hint
            or "Native call" in hint or hint.splitlines()[-1].strip() != "vox " + " ".join(replay)):
        raise ValueError(f"missing a small counterexample or replay command\n{hint}")
    issue, = p.vox(*replay, status=1)["diagnostics"]
    witness = issue["data"]
    if (issue["code"] != "V110" or witness["native"] != witness["observed"]
            or witness["native"] != dict(value=dict(tag="Some", value=0))
            or witness["nativePredicate"] != dict(name="right", value=False)):
        raise ValueError("expected the compiled form of the same mistake")

    p.write("lookup.ml", good)
    result = p.vox(*args)
    evidence = result["evidence"]
    if (evidence["claims"] != ["Code.safe_right", "Code.contract_read"]
            or evidence["axioms"] or evidence["kernels"] != ["new", "proved"]
            or evidence != p.vox("verify", "--module", "lookup.ml", evidence["directory"])):
        raise ValueError("expected two replayable claims without any companion")
    again = report(*args)
    if ("Reused local evidence" not in again or "read ensures right" not in again
            or "Safety only." in again):
        raise ValueError(f"incomplete report on the repaired function\n{again}")
    print("Lookup proved safe, replayed the wrong value and checked the repair.", flush=True)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox lookup ") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
