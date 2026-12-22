"""Check the earliest result, the absence case and the order of native evaluation."""
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from arithmetic.check import scalar
from programs.check import Project

SOURCE = (HERE / "timings.ml").read_text()
CLAIMS = ["Code.safe_too_slow", "Code.contract_slow", "Code.safe_negative",
          "Code.safe_clock_error", "Code.safe_missing"]
RULES = ("Machine", "Checked", "Direct", "Contract", "Search", "Reference")


def faults(p):
    for old, new, actual, wanted in (("ms > budget", "ms >= budget", "Some", "None"),
                                      ("i > budget", "i >= budget", "None", "Some")):
        p.write("wrong.ml", SOURCE.replace(old, new))
        d = p.replay("wrong", "first", out="threshold-" + actual)
        if (d["fault"]["searchIndex"] != 0 or d["inputs"][1]["length"] != 1
                or d["native"]["value"]["tag"] != actual or d["nativeCriterion"]["value"]["tag"] != wanted
                or d["nativeCriterion"]["name"] != "too_slow"):
            raise ValueError("the threshold itself distinguishes the two programs")
    p.write("wrong.ml", """let two (xs : int iarray) = Iarray.length xs >= 2
let positive (xs : int iarray) i =
  0 <= i && i < Iarray.length xs && Iarray.get xs i > 0
let first (xs : int iarray) = Iarray.find_index (fun x -> x >= 0) xs
[@@vox.first positive]
[@@vox.requires two]
""")
    issue, = p.vox("diagnose", "wrong.ml", "--run", "--max-elements", "1", status=1)["diagnostics"]
    if issue["data"].get("skipped") != dict(elements=2, limit=1):
        raise ValueError("bound the native input and count no output array")
    p.write("wrong.ml", """let before (xs : int iarray) i = i = 0
let ok (xs : int iarray) = Iarray.find_index (fun _ -> true) xs
[@@vox.first before]
""")
    failed = p.reject("wrong", "irrelevant", "V302")
    if "inputs" in failed or "No failing search" not in failed["message"]:
        raise ValueError("a later mismatch is no evidence against the actual first match")
    p.write("wrong.ml", "let f (xs : int iarray) = Iarray.find_index (fun x -> 1 / x > 0) xs\n")
    d = p.replay("wrong", "division_by_zero")
    if d["fault"]["searchIndex"] != 0 or d["native"] != dict(exception="Division_by_zero"):
        raise ValueError("expected an actual failure at position zero")


def handwritten(p, operation="find_index"):
    module, marker = {"find_opt": ("Found", "first"), "find_index": ("Search", "first"),
                      "for_all": ("Decision", "test"), "exists": ("Decision", "test")}[operation]
    text = f"""let live (_ : int iarray) (_ : int) = true
let first (xs : int iarray) = Iarray.{operation} (fun _ -> true) xs
[@@vox.{marker} live]
"""
    p.write("flags.ml", text)
    goal = p.vox("model", "flags.ml", "--goal", "first")
    if module + ".Checks" not in goal["goal"] or goal["template"].count("?") != 1:
        raise ValueError("expected just the local test obligation")
    p.write("flags.antt", goal["template"])
    p.reject("flags", "unfinished", "V302")
    proof = goal["template"].replace("λ i live. ?", "λ i live. (live, λ _. refl)")
    p.write("flags.antt", "from std.Path use refl\n\n" + proof)
    support = RULES if module == "Search" else (*RULES, module)
    result = scalar(p, "flags", ["Code.safe_live", "proof_first"], support)
    if result["written"] != {"proof_first": goal["goal"]} or module + ".Verified" not in goal["goal"]:
        raise ValueError("a hand proof must cover the same search result")
    p.write("flags.ml", text.replace("-> true", "-> false"))
    p.reject("flags", "changed-test", "V302")
    p.write("flags.ml", text.replace("= true", "= false", 1))
    p.reject("flags", "changed-rule", "V302")


def check(p):
    for name in ("timings.ml", "timings.mli", "main.ml", "tests/native.ml"):
        shutil.copyfile(HERE / name, p.root / Path(name).name)
    result = scalar(p, "timings", CLAIMS, (*RULES, "Choice"))
    if "parallel" in result or any(name.startswith("aurox") for name in result["native"]):
        raise ValueError("a search needs no scheduler")
    for name, offset in (("slow", 1), ("missing", 0), ("clock_error", 0)):
        call = result["searches"]["calls"][name]
        if call["operation"] != "Iarray.find_index" or call["lengthParameter"] != offset:
            raise ValueError("wrong search " + name)
    claim = result["statements"]["Code.contract_slow"]
    if '"vox.Code.Search.Verified"' not in claim or '"vox.Code.run₀_too_slow"' not in claim:
        raise ValueError("wrong search condition")
    goal = p.vox("model", "timings.ml", "--goal", "slow")
    if goal["searches"] != result["searches"]:
        raise ValueError("missing the search assumptions")
    p.edits("timings", "timings", ["timings.ml", "timings.mli", "timings/Code/Search.antt",
                                   "timings/timings.o", "timings/result.json"])
    p.run_plain(p.root / "timings", ("timings",), [
        ("main", "over 50 at 2\nover 80 none\nclock error at 1\nmissing at 2\n"),
        ("native", "27447 searches passed\n")])
    interface = (HERE / "timings.mli").read_text()
    p.write("timings.mli", interface.replace("[@@vox.first too_slow]", ""))
    p.reject("timings", "weakened", "V301")
    p.write("timings.mli", interface)
    faults(p)
    handwritten(p)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-search-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
