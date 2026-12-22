"""Cross-check first items and positions on the installed compiler."""
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from arithmetic.check import scalar
from latency.check import RULES, handwritten
from programs.check import Project

CLAIMS = ["Code.safe_funded", "Code.safe_affordable", "Code.contract_price",
          "Code.contract_position", "Code.safe_withdrawn"]


def faults(p):
    p.write("wrong.ml", """let need_pair (xs : int iarray) =
  Iarray.length xs >= 2 && Iarray.get xs 0 = 2 && Iarray.get xs 1 = 3
let above (xs : int iarray) i =
  0 <= i && i < Iarray.length xs && Iarray.get xs i > 2
let first (xs : int iarray) =
  Iarray.find_opt (fun x -> x >= 2) xs
[@@vox.requires need_pair]
[@@vox.first above]
""")
    d = p.replay("wrong", "first", out="different")
    if (d["fault"]["searchIndex"] != 0 or d["native"]["value"] != dict(tag="Some", value=2)
            or d["nativeCriterion"]["value"] != dict(tag="Some", value=3)):
        raise ValueError("two present answers must still agree")
    p.write("wrong.ml", """let pair (xs : int iarray) =
  Iarray.length xs >= 2 && Iarray.get xs 0 = Iarray.get xs 1
let second (_ : int iarray) i = i = 1
let first (xs : int iarray) =
  Iarray.find_opt (fun _ -> true) xs
[@@vox.requires pair]
[@@vox.first second]
""")
    issue = p.reject("wrong", "equal", "V302")
    if "inputs" in issue or "No failing search" not in issue["message"]:
        raise ValueError("there was no observable difference")
    p.write("wrong.ml", """let missing (xs : int option iarray) i =
  i >= 0 && i < Iarray.length xs &&
  (match Iarray.get xs i with Some _ -> false | None -> true)

let first_missing (xs : int option iarray) =
  Iarray.find_opt (fun x -> match x with None -> false | Some _ -> false) xs
[@@vox.first missing]
""")
    d = p.replay("wrong", "first", out="missing")
    if (d["native"]["value"] != dict(tag="None")
            or d["nativeCriterion"]["value"] != dict(tag="Some", value=dict(tag="None"))):
        raise ValueError("the search found a missing item")
    p.write("wrong.ml", """let available (xs : bool option iarray) =
  Iarray.length xs >= 1 && (match Iarray.get xs 0 with Some b -> b | None -> false)
let never (_ : bool option iarray) (_ : int) = false
let first (xs : bool option iarray) =
  Iarray.find_opt (fun _ -> true) xs
[@@vox.requires available]
[@@vox.first never]
""")
    d = p.replay("wrong", "first", out="present")
    if d["native"]["value"] != dict(tag="Some", value=dict(tag="Some", value=True)):
        raise ValueError("lost the inner optional value")


def check(p):
    for name in ("quotes.ml", "quotes.mli", "main.ml", "tests/native.ml"):
        shutil.copyfile(HERE / name, p.root / Path(name).name)
    result = scalar(p, "quotes", CLAIMS, (*RULES, "Found", "Choice"))
    if "parallel" in result or any(name.startswith("aurox") for name in result["native"]):
        raise ValueError("a single immutable search needs no scheduler")
    for name, method, theorem in (("price", "find_opt", "Found"), ("position", "find_index", "Search")):
        call = result["searches"]["calls"][name]
        if call["operation"] != "Iarray." + method or call["lengthParameter"] != 1:
            raise ValueError("changed search method or array")
        claim = result["statements"]["Code.contract_" + name]
        for key in ("Contract.given", "funded", theorem + ".Verified", "run₀_affordable"):
            if '"vox.Code.' + key + '"' not in claim:
                raise ValueError("missing " + key + " in " + claim)
    p.edits("quotes", "quotes", ["quotes.ml", "quotes.mli", "quotes/Code/Found.antt",
                                 "quotes/Code/Search.antt", "quotes/quotes.o", "quotes/result.json"])
    p.run_plain(p.root / "quotes", ("quotes",), [
        ("main", "position 2\nprice 30\nunder 10 none\nfound a withdrawal\n"),
        ("native", "27447 answers checked\n")])
    interface = (HERE / "quotes.mli").read_text()
    p.write("quotes.mli", interface.replace("[@@vox.first affordable]", "", 1))
    p.reject("quotes", "weakened", "V301")
    p.write("quotes.mli", interface)
    faults(p)
    handwritten(p, "find_opt")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-offers-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
