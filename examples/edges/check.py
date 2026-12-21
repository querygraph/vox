"""Compare a loop with a map and two parallel schedules, including native witnesses."""
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from parallel.check import compare, prove, run
from programs.check import Project
from words.check import RANGES, UNITS

SOURCE = (HERE / "edges.ml").read_text()
CLAIMS = ["Code.safe_direct", "Code.contract_serial", "Code.contract_fresh", "Code.contract_reuse"]


def budget(p, count):
    failure, = p.vox("diagnose", "wrong.ml", "--run", "--max-elements", str(count - 1),
                     status=1)["diagnostics"]
    if failure["data"].get("skipped") != dict(elements=count, limit=count - 1):
        raise ValueError("count the ranges and every allocated buffer in both programs")


def disagreement(p):
    direct, rest = SOURCE.split("let serial", 1)
    serial, rest = ("let serial" + rest).split("let fresh", 1)
    fixed, reuse = ("let fresh" + rest).split("let reuse", 1)
    fixed = fixed.replace("grain:256", "grain:3")
    p.write("wrong.ml", direct + fixed.replace("if i = 0 then", "if i = 0 || i = 3 then"))
    d = p.replay("wrong", "difference", out="missing")
    last = dict(index=1, start=3, stop=4)
    if (d["range"] != last or d["firstDifferenceRange"] != last
            or d["nativeReference"] != dict(name="direct", value=True)
            or d["firstDifference"] != dict(position=3, reference=True, worker=False)):
        raise ValueError("missed a rise at the start of the last range")
    budget(p, 18)  # four readings, three buffers of four, two ranges

    reused = direct + serial + "let reuse" + reuse.replace(" < Iarray.get xs i", " <= Iarray.get xs i")
    p.write("wrong.ml", reused)
    d = p.replay("wrong", "difference", out="plateau")
    if (d["settings"] != dict(jobs=2, grain=1)
            or d["nativeReference"] != dict(name="serial", value=False)
            or d["firstDifference"] != dict(position=1, reference=False, worker=True)):
        raise ValueError("equal readings must not start a rise")
    budget(p, 12)  # two readings, four buffers of two, two ranges

    p.write("wrong.ml", """let direct (xs : int iarray) = Iarray.map (fun _ -> false) xs

let fresh (xs : int iarray) =
  let out = Array.make (Iarray.length xs) false in
  let _ = Aurox.Scheduler.map ~jobs:8 ~grain:3 (Iarray.length xs)
    (fun lo hi ->
      for i = lo to hi - 1 do
        if i = 4 then out.(i) <- true
        else out.(i) <- i = 0
      done) in
  Iarray.of_array out
[@@vox.same_as direct]
""")
    d = p.replay("wrong", "difference", out="two")
    if (d["fault"]["position"] != 4 or d["range"] != dict(index=1, start=3, stop=5)
            or d["firstDifference"]["position"] != 0
            or d["firstDifferenceRange"] != dict(index=0, start=0, stop=3)):
        raise ValueError("the first difference may belong to a different range")


def manual(p):
    text = """let direct (xs : int iarray) = Iarray.init (Iarray.length xs) (fun _ -> true)

let split pool ~jobs ~grain (xs : int iarray) =
  let out = Array.make (Iarray.length xs) false in
  let _ = Aurox.Scheduler.map ~pool ~jobs ~grain (Iarray.length xs)
    (fun lo hi -> for i = lo to hi - 1 do out.(i) <- true done) in
  Iarray.of_array out
[@@vox.same_as direct]
"""
    p.write("flags.ml", text)
    goal = p.vox("model", "flags.ml", "--goal", "split")
    p.write("flags.antt", goal["template"])
    p.reject("flags", "unfinished", "V302")
    proof = goal["template"].replace("λ i live. ?", "λ i live. (tt, refl)")
    p.write("flags.antt", "from std.Path use refl\n\n" + proof)
    result = prove(p, "flags", ["Code.safe_direct", "proof_split"], scheduler=RANGES, units=UNITS)
    if (result["written"] != {"proof_split": goal["goal"]}
            or "Reference.AllSlices" not in goal["goal"] or "Reference.agrees (direct" not in goal["goal"]):
        raise ValueError("the handwritten proof must establish the whole comparison")
    p.write("flags.ml", text.replace("-> true", "-> false", 1))
    p.reject("flags", "changed-reference", "V302")
    p.write("flags.ml", text.replace("out.(i) <- true", "out.(i) <- false"))
    p.reject("flags", "changed-store", "V302")


def check(p):
    for file in ("edges.ml", "edges.mli", "main.ml", "tests/native.ml"):
        shutil.copyfile(HERE / file, p.root / Path(file).name)
    result = prove(p, "edges", CLAIMS, scheduler=RANGES, units=UNITS)
    for name, target, law in [("serial", "direct", "Filled"), ("fresh", "direct", "Slices"),
                              ("reuse", "serial", "AllSlices")]:
        conclusion = result["statements"]["Code.contract_" + name]
        if f'"vox.Code.Reference.{law}"' not in conclusion or f'"vox.Code.{target}"' not in conclusion:
            raise ValueError("wrong comparison for " + name)
    p.edits("edges", "edges", ["edges.ml", "edges.mli", "edges/Code/Reference.antt",
                                "edges/Code/Parallel.antt", "edges/edges.o", "edges/aurox__Scheduler.o"])
    compare(p, "edges", ("edges",), units=UNITS)
    run(p, "edges", ("edges",), "main", "1\n4\n5\n", units=UNITS)
    run(p, "edges", ("edges",), "native", "1152 schedules passed\n", units=UNITS)
    print("1152 schedules at each of 1, 2, 4 and 8 domains.", flush=True)
    interface = (HERE / "edges.mli").read_text()
    for name, new in (("weaker", ""), ("mixed", "[@@vox.same_as direct]")):
        p.write("edges.mli", interface.replace("[@@vox.same_as serial]", new))
        p.reject("edges", name, "V301")
    p.write("edges.mli", interface)
    disagreement(p)
    manual(p)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-edges-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
