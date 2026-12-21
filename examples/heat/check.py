"""Prove both schedule checks and exercise their native order on empty arrays."""
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from parallel.check import compare, prove, run
from programs.check import Project
from words.check import RANGES, UNITS

SOURCE = (HERE / "heat.ml").read_text()
CLAIMS = ["Code.safe_marked", "Code.contract_scan", "Code.contract_fixed",
          "Code.contract_tiles", "Code.contract_items", "Code.contract_direct"]


def rejected(p):
    one = SOURCE.split("\nlet fixed")[0]
    for why, old, new in [
        ("swapped", "map ~pool ~jobs ~grain", "map ~pool ~jobs:grain ~grain:jobs"),
        ("ignored", "map ~pool ~jobs ~grain", "map ~pool ~jobs:8 ~grain"),
        ("filler", "values) false", "values) (jobs = 2)"),
        ("worker", "mask.(i) <- Iarray.get values i > limit", "mask.(i) <- Iarray.get values i > jobs"),
        ("position", "mask.(i)", "mask.(lo)"),
    ]:
        if one.count(old) != 1:
            raise ValueError("ambiguous test " + why)
        p.write("changed.ml", one.replace(old, new))
        p.reject("changed", why, "V201")
    for label, parameter, grain in [("~grain", {"grain": 1}, 1), ("~jobs", {"jobs": 2}, 3)]:
        call = "~jobs:4 ~grain" if label == "~grain" else "~jobs ~grain:3"
        edited = one.replace("scan pool ~jobs ~grain", "scan pool " + label)
        edited = edited.replace("map ~pool ~jobs ~grain", "map ~pool " + call)
        p.write("changed.ml", edited.replace("mask.(i) <- Iarray.get values i > limit",
                                           "mask.(i) <- Iarray.get values (i + 1) > limit"))
        d = p.replay("changed", "bounds", out="overrun-" + label[1:])
        n = d["inputs"][1]["length"]
        k = (n - 1) // grain
        if (d["settings"] != parameter or d["firstFailure"] != n - 1
                or d["range"] != dict(index=k, start=k * grain, stop=n)
                or d["native"] != dict(exception="Invalid_argument")):
            raise ValueError("wrong arguments or owning range in replay")


def hand(p):
    p.write("alive.ml", """let all ~jobs (xs : int iarray) =
  let out = Array.make (Iarray.length xs) false in
  let _ = Aurox.Scheduler.map ~jobs ~grain:7 (Iarray.length xs)
    (fun lo hi -> for i = lo to hi - 1 do out.(i) <- true done) in
  Iarray.of_array out
[@@vox.check]
""")
    goal = p.vox("model", "alive.ml", "--goal", "all")
    template = goal["template"]
    p.write("alive.antt", template)
    fault = p.reject("alive", "hole", "V302")
    if "proof_all" not in fault["goal"]:
        raise ValueError("expected the worker's actual goal")
    p.write("alive.antt", "from std.Path use refl\n\n" + template.replace("?", "refl"))
    result = prove(p, "alive", ["proof_all"], scheduler=RANGES, units=UNITS)
    if (result["statements"]["proof_all"] != '"vox.Code.Goal_all"'
            or result["written"] != {"proof_all": goal["goal"]}
            or "Parallel.AllSlices" not in goal["goal"] or "Parallel.allSlices" not in goal["goal"]):
        raise ValueError("lost the check of the labelled setting")


def check(p):
    for file in ("heat.ml", "heat.mli", "main.ml", "tests/native.ml"):
        shutil.copyfile(HERE / file, p.root / Path(file).name)
    result = prove(p, "heat", CLAIMS, scheduler=RANGES, units=UNITS)
    for name, offset, law in [("scan", 3, "AllSlices"), ("tiles", 1, "AllSlices"),
                              ("fixed", 1, "Slices"), ("items", 2, "AllSettings")]:
        site = result["parallel"]["calls"][name]
        if (site["lengthParameter"] != offset + 1 or
                f'"vox.Code.Parallel.{law}"' not in result["statements"]["Code.contract_" + name]):
            raise ValueError("missing schedule check for " + name)
    p.edits("heat", "heat", ["heat.ml", "heat.mli", "heat/Code/Parallel.antt",
                             "heat/aurox__Scheduler.o", "heat/heat.o", "heat/native.json"])
    compare(p, "heat", ("heat",), units=UNITS)
    run(p, "heat", ("heat",), "main", "1\n3\nscan invalid parallel range\nitems invalid parallelism\n",
        units=UNITS)
    run(p, "heat", ("heat",), "native", "896 schedules passed\n", units=UNITS)
    print("896 schedules at each of 1, 2, 4 and 8 domains.", flush=True)
    rejected(p)
    hand(p)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-heat-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
