"""Distinguish safe parallel execution from the answer at every live index."""
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from parallel.check import compare, prove, run
from pools.check import POOL
from programs.check import Project

SOURCE = (HERE / "panel.ml").read_text()
SIGNATURE = (HERE / "panel.mli").read_text()
SCALAR = ["Code.safe_correct", "Code.safe_advance"]
CLIENT = ["Code.contract_press", "Code.contract_again"]
ACCESS = "fun i -> advance (Iarray.get counts i)"
WRONG = "fun _ -> advance (Iarray.get counts 0)"


def wrong_index(p):
    # A callback always runs on a nonempty array. Cell zero is safe.
    p.write("panel.ml", SOURCE.replace(ACCESS, WRONG))
    p.write("panel.mli", SIGNATURE.replace("  [@@vox.ensures_each correct]\n", ""))
    prove(p, "panel", SCALAR + ["Code.safe_press", "Code.safe_again"],
          out="only-safe", scheduler=POOL)
    p.write("panel.mli", SIGNATURE)
    for worker in ("press", "again"):
        before, after = SOURCE.split("let again")
        if worker == "press":
            before = before.replace(ACCESS, WRONG)
        else:
            after = after.replace(ACCESS, WRONG)
        p.write("panel.ml", before + "let again" + after)
        witness = p.replay("panel", "postcondition", out="wrong-" + worker)
        if (witness["function"] != worker or witness["fault"]["position"] != 1
                or witness["fault"]["arguments"] != [*witness["inputs"], 1, witness["native"]["value"]]
                or witness["nativePredicate"] != dict(name="correct", value=False)
                or ("settings" in witness) != (worker == "again")):
            raise ValueError("expected the predicate on the wrong result at position one")


def faults(p):
    p.write("panel.ml", SOURCE.replace("n + 1 else n", "n else n"))
    stopped = p.replay("panel", "postcondition")
    if stopped["nativePredicate"] != dict(name="correct", value=False):
        raise ValueError("the original value should violate correct")
    fail = 'fun i -> if i = 0 then invalid_arg "stopped" else advance (Iarray.get counts i)'
    p.write("panel.ml", SOURCE.replace(ACCESS, fail, 1))
    raised = p.replay("panel", "raised")
    if raised["firstFailure"] != 0 or bytes(raised["native"]["message"]) != b"stopped":
        raise ValueError("an exception cannot satisfy the result predicate")
    p.write("panel.ml", SOURCE)
    p.write("panel.mli", SIGNATURE.replace("ensures_each correct", "ensures_each advance"))
    p.reject("panel", "wrong-predicate", "V301")
    p.write("panel.mli", SIGNATURE)


def evidence(p):
    result = prove(p, "panel", SCALAR + CLIENT, scheduler=POOL)
    for worker, theorem in [("press", "Verified"), ("again", "AllSettings")]:
        clause = result["contracts"][worker]["ensures_each"]
        goal = result["statements"]["Code.contract_" + worker]
        if (clause["name"] != "correct" or clause["file"] != "panel.mli"
                or "vox.Code.Parallel." + theorem not in goal
                or '("vox.Code.correct" lo₀ hi₀ p₀ i₀)) "Prim.⊥"' not in goal):
            raise ValueError("the checked proposition must promise a result at the callback index")
    p.edits("panel", "panel", ["panel.ml", "panel.mli", "panel/Code.antt",
                                "panel/Code/Parallel.antt", "panel/Code/Contract.antt",
                                "panel/panel.cmt", "panel/panel.o"])


def check(p):
    for name in ("panel.ml", "panel.mli", "main.ml", "tests/native.ml"):
        shutil.copyfile(HERE / name, p.root / Path(name).name)
    wrong_index(p)
    faults(p)
    evidence(p)
    compare(p, "panel", ("panel",))
    run(p, "panel", ("panel",), "main", "42 true true\n" * 2)
    expected = "10 fixed batches and 120 pooled batches passed"
    run(p, "panel", ("panel",), "native", expected + "\n")
    print(expected, "at 1, 2, 4 and 8.", flush=True)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-panel-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
