"""Compare both native answers and distinguish an in-range error from a correct one."""
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from parallel.check import compare, prove, run
from pools.check import POOL
from programs.check import Project

CLAIMS = ["Code.safe_ordered", "Code.safe_within", "Code.contract_direct",
          "Code.contract_limit", "Code.contract_clipped", "Code.contract_audit"]


def handwritten(p):
    p.write("flags.ml", """let baseline (xs : int iarray) = Iarray.init (Iarray.length xs) (fun _ -> true)

let batched (xs : int iarray) =
  Aurox.Parallel.init ~jobs:3 ~grain:2 (Iarray.length xs) (fun _ -> true)
[@@vox.same_as baseline]
""")
    goal = p.vox("model", "flags.ml", "--goal", "batched")
    if "Reference.matches (baseline" not in goal["goal"] or goal["template"].count("?") != 1:
        raise ValueError("expected a comparison at the given index")
    p.write("flags.antt", goal["template"])
    p.reject("flags", "unfinished", "V302")
    text = goal["template"].replace("λ i live. ?", "λ i live. (tt, refl)")
    p.write("flags.antt", "from std.Path use refl\n\n" + text)
    prove(p, "flags", ["Code.safe_baseline", "proof_batched"])
    p.write("flags.ml", (p.root / "flags.ml").read_text().replace("-> true", "-> false", 1))
    p.reject("flags", "changed-reference", "V302")


def faults(p):
    source = (HERE / "limiter.ml").read_text()
    wrong = source.replace("then hi else x", "then hi else lo")
    weak = wrong.replace("[@@vox.same_as direct]", "[@@vox.ensures_each within]")
    p.write("weak.ml", weak)
    result = prove(p, "weak", CLAIMS, scheduler=POOL)
    if '"vox.Code.within"' not in result["statements"]["Code.contract_limit"]:
        raise ValueError("did not check the weaker promise")
    p.write("different.ml", wrong)
    d = p.replay("different", "difference", out="range")
    if (d["inputs"] != [0, 1, dict(length=1, default=0, cells=[dict(index=0, value=1)])]
            or d["nativeReference"] != dict(name="direct", value=1)
            or d["native"] != dict(value=0)
            or d["firstDifference"] != dict(position=0, reference=1, worker=0)):
        raise ValueError("wrong first difference")

    p.write("tag.ml", source.replace("then None else Some x", "then Some x else Some x"))
    d = p.replay("tag", "difference", out="absent")
    if (d["nativeReference"] != dict(name="clipped", value=dict(tag="None"))
            or d["native"]["value"]["tag"] != "Some"):
        raise ValueError("mistook a missing reading for a payload")
    p.write("guard.ml", source.replace("[@@vox.requires ordered]\n[@@vox.same_as direct]",
                                       "[@@vox.same_as direct]"))
    p.reject("guard", "domain", "V301")
    p.write("alias.ml", source.replace("same_as direct", "same_as clipped"))
    p.reject("alias", "type", "V301")


def check(p):
    for file in ("limiter.ml", "limiter.mli", "main.ml", "tests/native.ml"):
        shutil.copyfile(HERE / file, p.root / Path(file).name)
    result = prove(p, "limiter", CLAIMS, scheduler=POOL)
    for worker, direct, theorem in (("limit", "direct", "AllSettings"), ("audit", "clipped", "Verified")):
        statement = result["statements"]["Code.contract_" + worker]
        if (f'"vox.Code.Reference.{theorem}"' not in statement
                or f'"vox.Code.{direct}"' not in statement or f'"vox.Code.{worker}"' not in statement
                or result["contracts"][worker]["same_as"]["name"] != direct):
            raise ValueError("different reference for " + worker)
    p.edits("limiter", "limiter", ["limiter.ml", "limiter.mli", "limiter/Code.antt",
                                   "limiter/Code/Reference.antt", "limiter/Code/Direct.antt",
                                   "limiter/Code/Parallel.antt", "limiter/limiter.cmt", "limiter/result.json"])
    compare(p, "limiter", ("limiter",))
    run(p, "limiter", ("limiter",), "main", "-8 -8 3 8 8\n-12 . . . 11\n")
    expected = "84 reference pairs and 1344 pooled batches passed"
    run(p, "limiter", ("limiter",), "native", expected + "\n")
    print(expected, "at 1, 2, 4 and 8.", flush=True)
    faults(p)
    handwritten(p)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-limiter-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
