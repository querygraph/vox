"""Check the actual input validator before reporting a failing worker."""
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from arithmetic.check import scalar
from parallel.check import compare, prove, run
from pools.check import POOL
from programs.check import Project

SOURCE = (HERE / "counters.ml").read_text()
CLAIMS = ["Code.safe_usable", "Code.contract_increment", "Code.contract_batch",
          "Code.safe_present", "Code.contract_extract"]


def handwritten(p):
    source = """let visible (a : int iarray) = Iarray.for_all (fun _ -> true) a
let mark (a : int iarray) = Iarray.map (fun _ -> true) a
[@@vox.requires visible]
[@@vox.check]
"""
    p.write("flags.ml", source)
    goal = p.vox("model", "flags.ml", "--goal", "mark")
    if "Guard.Cases (visible" not in goal["goal"] or "Guard.given (visible" not in goal["goal"]:
        raise ValueError("the same validator must guard the local proof and the result")
    p.write("flags.antt", goal["template"])
    p.reject("flags", "unfinished", "V302")
    proof = goal["template"].replace("λ i live. ?", "λ i live. (live, λ _. (live, λ _. refl))")
    p.write("flags.antt", "from std.Path use refl\n\n" + proof)
    support = ("Contract", "Decision", "Direct", "Guard", "Checked", "Machine", "Search")
    result = scalar(p, "flags", ["Code.safe_visible", "proof_mark"], support)
    if result["written"] != {"proof_mark": goal["goal"]}:
        raise ValueError("unrecognized handwritten goal")
    p.write("flags.ml", source.replace("-> true", "-> false", 1))
    p.reject("flags", "changed-validator", "V302")
    p.write("flags.ml", source.replace("Iarray.map (fun _ -> true)", "Iarray.map (fun _ -> false)"))
    p.reject("flags", "changed-worker", "V302")


def exact(p):
    p.write("exact.ml", """let present (xs : int option iarray) =
  Iarray.for_all (fun x -> Option.is_some x) xs

let original (xs : int option iarray) i v =
  0 <= i && i < Iarray.length xs &&
  match Iarray.get xs i with None -> false | Some n -> n = v

let copy (xs : int option iarray) =
  Iarray.map (fun x -> Option.get x) xs
[@@vox.requires present]
[@@vox.ensures_each original]
""")
    support = ("Machine", "Direct", "Guard", "Decision", "Choice", "Search", "Checked", "Contract")
    proof = scalar(p, "exact", ["Code.safe_present", "Code.safe_original", "Code.contract_copy"],
                   support)
    if '"vox.Code.original"' not in proof["statements"]["Code.contract_copy"]:
        raise ValueError("lost the output condition under validation")


def faults(p):
    p.write("wrong.ml", SOURCE.replace("x < max_int", "x <= max_int"))
    d = p.replay("wrong", "overflow", out="weak")
    if (d["nativePrecondition"] != dict(name="usable", value=True) or d["fault"]["position"] != 0
            or d["inputs"][0]["length"] != 1 or d["native"]["value"] != d["fault"]["wrapped"]):
        raise ValueError("expected one admitted counter wrapping at zero")
    issue, = p.vox("diagnose", "wrong.ml", "--run", "--max-elements", "1", status=1)["diagnostics"]
    if issue["data"].get("skipped") != dict(elements=2, limit=1):
        raise ValueError("respect the replay limit before invoking the guard")
    p.write("wrong.ml", SOURCE.replace("i + 1", "i + 2"))
    d = p.replay("wrong", "overflow", out="batch")
    if (d["function"] != "batch" or d["nativePrecondition"] != dict(name="usable", value=True)
            or d["native"]["value"] != d["fault"]["wrapped"]):
        raise ValueError("the pooled worker must disagree on a permitted input")
    p.write("wrong.ml", SOURCE.replace("Option.is_some x", "Option.is_none x"))
    d = p.replay("wrong", "option_get", out="missing")
    if (d["nativePrecondition"] != dict(name="present", value=True)
            or d["native"]["exception"] != "Invalid_argument"):
        raise ValueError("a missing item must reach the real call")
    p.write("wrong.ml", SOURCE.replace("for_all", "exists", 1))
    p.reject("wrong", "some", "V301")
    p.write("wrong.ml", """let checked (_ : int iarray) (b : int iarray) =
  Iarray.for_all (fun n -> n < max_int) b
let increment a (b : int iarray) = Iarray.map succ a [@@vox.requires checked]
""")
    p.reject("wrong", "array", "V301")


def check(p):
    for name in ("counters.ml", "counters.mli", "main.ml", "tests/native.ml"):
        shutil.copyfile(HERE / name, p.root / Path(name).name)
    result = prove(p, "counters", CLAIMS, scheduler=POOL)
    for name, guard in (("increment", "usable"), ("batch", "usable"), ("extract", "present")):
        claim = result["statements"]["Code.contract_" + name]
        if ('"vox.Code.Guard.given" ("vox.Code.' + guard + '"' not in claim
                or not result["contracts"][name]["requires"]["universal"]):
            raise ValueError("wrong validator for " + name)
    if '"vox.Code.Reference.AllSettings"' not in result["statements"]["Code.contract_batch"]:
        raise ValueError("the replacement must still cover the dynamic settings")
    p.edits("counters", "counters", ["counters.ml", "counters.mli", "counters/Code/Guard.antt",
                                     "counters/Code/Decision.antt", "counters/Code/Search.antt",
                                     "counters/counters.o", "counters/result.json"])
    compare(p, "counters", ("counters",))
    run(p, "counters", ("counters",), "main", "4 2 5\nwould overflow\n7 8\nmissing counter\n")
    expected = "880 guarded batches passed"
    run(p, "counters", ("counters",), "native", expected + "\n")
    print(expected, "at 1, 2, 4 and 8.", flush=True)
    interface = (HERE / "counters.mli").read_text()
    p.write("counters.mli", interface.replace("[@@vox.requires usable]", "", 1))
    p.reject("counters", "weakened", "V301")
    p.write("counters.mli", interface)
    faults(p)
    handwritten(p)
    exact(p)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-counters-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
