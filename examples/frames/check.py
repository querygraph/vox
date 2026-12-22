"""Use the installed command to prove and replay both kinds of decision."""
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from arithmetic.check import scalar
from latency.check import RULES, handwritten
from programs.check import Project

SOURCE = (HERE / "frames.ml").read_text()
CLAIMS = ["Code.safe_fits", "Code.safe_invalid", "Code.contract_ready",
          "Code.contract_rejected", "Code.safe_incomplete"]


def faults(p):
    for fn, old, new, answer in (("ready", "n > 0", "n >= 0", True),
                                 ("rejected", "n <= 0 || cap", "n < 0 || cap", False)):
        p.write("wrong.ml", SOURCE.replace(old, new))
        d = p.replay("wrong", "test", out=fn)
        if (d["function"] != fn or d["fault"]["searchIndex"] != 0
                or d["native"]["value"] is not answer or d["nativeCriterion"]["value"] is answer):
            raise ValueError("a zero-length frame distinguishes the rules")
    p.write("wrong.ml", """let two (xs : int iarray) = Iarray.length xs >= 2
let enough (xs : int iarray) i =
  0 <= i && i < Iarray.length xs && Iarray.get xs i > 0
let first (xs : int iarray) = Iarray.exists (fun x -> x >= 0) xs
[@@vox.test enough]
[@@vox.requires two]
""")
    problem, = p.vox("diagnose", "wrong.ml", "--run", "--max-elements", "1", status=1)["diagnostics"]
    if problem["data"].get("skipped") != dict(elements=2, limit=1):
        raise ValueError("native replay must respect the limit")
    p.write("wrong.ml", """let known (xs : int iarray) = Iarray.length xs >= 2 && Iarray.get xs 0 = 1
let f (xs : int iarray) = Iarray.exists (fun n -> 1 / n > 0) xs
[@@vox.requires known]
""")
    untouched = p.reject("wrong", "early", "V302")
    if "inputs" in untouched or "No failing search" not in untouched["message"]:
        raise ValueError("the first success makes the later division unreachable")
    p.write("wrong.ml", """let f (xs : int iarray) = Iarray.for_all (fun n -> 1 / n > 0) xs
""")
    d = p.replay("wrong", "division_by_zero")
    if d["native"] != dict(exception="Division_by_zero") or d["fault"]["searchIndex"] != 0:
        raise ValueError("a reached failure must include its position")
    p.write("wrong.ml", "let f (a : int iarray) = Iarray.exists (fun _ -> false) a [@@vox.check]\n")
    p.reject("wrong", "unsupported-truth", "V201")


def check(p):
    for name in ("frames.ml", "frames.mli", "main.ml", "tests/native.ml"):
        shutil.copyfile(HERE / name, p.root / Path(name).name)
    result = scalar(p, "frames", CLAIMS, (*RULES, "Decision", "Choice"))
    if "parallel" in result or any(name.startswith("aurox") for name in result["native"]):
        raise ValueError("a single validation uses the standard library")
    for name, op, test in (("ready", "for_all", "fits"), ("rejected", "exists", "invalid")):
        call = result["searches"]["calls"][name]
        if call["operation"] != "Iarray." + op or call["lengthParameter"] != 1:
            raise ValueError("the search changed operation or input")
        claim = result["statements"]["Code.contract_" + name]
        if '"vox.Code.Decision.Verified"' not in claim or '"vox.Code.run₀_' + test + '"' not in claim:
            raise ValueError("unrecognized verification statement")
    p.edits("frames", "frames", ["frames.ml", "frames.mli", "frames/Code/Decision.antt",
                                 "frames/Code/Search.antt", "frames/frames.o", "frames/result.json"])
    p.run_plain(p.root / "frames", ("frames",), [
        ("main", "ready true, rejected false\nready false, rejected true\n"
                 "ready true, rejected false\nincomplete true\n"),
        ("native", "43131 decisions checked\n")])
    interface = (HERE / "frames.mli").read_text()
    p.write("frames.mli", interface.replace("[@@vox.test fits]", ""))
    p.reject("frames", "weakened", "V301")
    p.write("frames.mli", interface)
    faults(p)
    handwritten(p, "for_all")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-frames-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
