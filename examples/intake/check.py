"""Verify public callers that discharge a private worker's condition."""
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from arithmetic.check import scalar
from programs.check import Project

SOURCE = (HERE / "intake.ml").read_text()
CLAIMS = ["Code.safe_valid", "Code.safe_later", "Code.contract_advance", "Code.entry_try_advance",
          "Code.safe_present", "Code.safe_original", "Code.contract_copy", "Code.entry_collect"]
ROUTES = {"try_advance": ("valid", "advance", "later"), "collect": ("present", "copy", "original")}


def faults(p):
    check = "if valid xs then Some (advance xs) else None"
    other = "let ok (xs : int iarray) = Iarray.for_all (fun _ -> true) xs\n"
    for name, replacement in (("removed", "Some (advance xs)"),
                              ("reversed", "if valid xs then None else Some (advance xs)"),
                              ("wrong-call", "if valid xs then Some xs else None"),
                              ("unrelated", "if ok xs then Some (advance xs) else None")):
        p.write("bad.ml", other + SOURCE.replace(check, replacement))
        p.reject("bad", name, "V201")
    p.write("bad.ml", """let good (xs : int iarray) (_ : int iarray) =
  Iarray.for_all (fun n -> n < max_int) xs
let work (xs : int iarray) (_ : int iarray) = Iarray.map succ xs [@@vox.requires good]
let call a b = if good a b then Some (work b a) else None
""")
    p.reject("bad", "swapped", "V201")
    p.write("bad.ml", SOURCE.replace("x < max_int", "x <= max_int"))
    p.reject("bad", "overflow", "V110")
    p.write("bad.ml", SOURCE.replace("fun x -> Option.get x", "fun _ -> 0"))
    p.reject("bad", "wrong-result", "V110")


def reports(p, proof):
    report = p.vox("check", "intake.ml", "-j", p.jobs)
    unit, = report["files"]
    public = {d["name"]: d["claims"] for d in unit["functions"] if d["public"]}
    if set(public) != ROUTES.keys():
        raise ValueError("the interface exposes only the two validated callers")
    for name, (test, work, rule) in ROUTES.items():
        route = proof["entryPoints"][name]
        claim = proof["statements"]["Code.entry_" + name]
        item, = public[name]
        if (item["kind"] != "entry" or item["validator"] != test or item["worker"] != work
                or item["using"] != "Code.contract_" + work or route["arguments"] != [0]
                or item["using"] != route["worker"]["claim"]
                or route["validator"]["claim"] != "Code.safe_" + test
                or '"vox.Code.Entry.Verified"' not in claim or '"vox.Code.' + rule + '"' not in claim):
            raise ValueError("lost a checked call or its postcondition")


def check(p):
    for name in ("intake.ml", "intake.mli", "main.ml", "tests/native.ml"):
        shutil.copyfile(HERE / name, p.root / Path(name).name)
    support = ("Machine", "Direct", "Guard", "Decision", "Choice", "Search", "Checked", "Contract", "Entry")
    result = scalar(p, "intake", CLAIMS, support)
    reports(p, result)
    p.edits("intake", "intake", ["intake.ml", "intake.mli", "intake/Code/Entry.antt", "intake/Code.antt",
                                 "intake/Code/Guard.antt", "intake/intake.o", "intake/result.json"])
    p.run_plain(p.root / "intake", ("intake",), [
        ("main", "accepted 3 2 -2 9\nrejected\naccepted 2 4 0\nrejected\naccepted 0\n"),
        ("native", "13237 public calls checked\n")])
    faults(p)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-intake-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
