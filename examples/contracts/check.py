"""A caller must establish the public conditions, even in a worker."""
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from arithmetic.check import scalar
from parallel.check import compare, prove, run
from programs.check import Project
from station.check import reject

RATE = ["Code.safe_room", "Code.safe_advanced", "Code.contract_step", "Code.safe_saturate",
        "Code.check_forward", "Code.contract_undo"]
INDEX = ["Code.safe_valid", "Code.safe_find", "proof_read"]
COUNTS = ["Code.safe_valid", "Code.safe_selected", "Code.contract_read", "Code.safe_batch",
          "Code.check_correct"]
SUPPORT = ("Machine", "Contract")


def source(name):
    return (HERE / name).read_text()


def declarations(project):
    rate = scalar(project, "rate", RATE, SUPPORT)
    index = scalar(project, "index", INDEX, SUPPORT + ("Choice",))
    workers = prove(project, "counts", COUNTS)
    for result, fn, pre, post in [(rate, "step", "room", "advanced"),
                                  (workers, "read", "valid", "selected")]:
        statement = result["statements"]["Code.contract_" + fn]
        if any('"vox.Code.' + part + '"' not in statement
               for part in (fn, pre, post, "Contract.given", "Contract.returns", "Machine.Fits")):
            raise ValueError("the kernel did not check the whole conditional contract")
    if (rate["contracts"]["undo"]["requires"]["name"] != "room"
            or index["contracts"]["read"]["requires"]["file"] != "index.mli"
            or workers["contracts"]["read"]["ensures"]["file"] != "counts.mli"
            or "Checked.require" not in (project.root / "counts/Code.antt").read_text()):
        raise ValueError("missing call or predicate")
    goal = project.vox("model", "index.ml", "--goal", "read", "--cases", "0")
    if (goal["proof"] or "Contract.given" not in goal["goal"]
            or index["written"] != {"proof_read": goal["goal"]}
            or index["statements"]["proof_read"] != '"vox.Code.Goal_read"'):
        raise ValueError("different condition on the hand proof")
    pending, = project.vox("diagnose", "index.ml")["diagnostics"]
    if pending["code"] != "V303":
        raise ValueError("pending proof marked complete")
    project.write("index.antt", goal["template"])
    hole = project.reject("index", "open", "V302")
    if hole["path"] != "index.antt" or "proof_read" not in hole["goal"]:
        raise ValueError("wrong location of goal")
    project.write("index.antt", source("index.antt"))
    return dict(rate=rate, index=index, counts=workers)


def changes(project):
    project.edits("rate", "rate", ["rate.ml", "rate/Code.antt", "rate/Code/Contract.antt",
                                    "rate/native.json", "rate/rate.o"])
    project.edits("index", "index", ["index.mli", "index.antt", "index/Lib.antt", "index/index.cmti"])
    project.edits("counts", "counts", ["counts.mli", "counts/Code/Checked.antt",
                                        "counts/Code/Parallel.antt", "counts/counts.cmx"])
    saved = (project.root / "counts/result.json").read_bytes()
    result = json.loads(saved)
    result["contracts"]["read"]["requires"]["name"] = "selected"
    project.write("counts/result.json", json.dumps(result))
    reject(project, "V301", "verify", "--module", "counts.ml", "counts")
    (project.root / "counts/result.json").write_bytes(saved)
    project.write("counts.mli", source("counts.mli").replace("requires valid", "requires selected"))
    problem = project.reject("counts", "bad-type", "V301")
    if problem["path"] != "counts.mli" or problem["span"][0][0] != 4:
        raise ValueError("wrong location of condition error")
    project.write("counts.mli", source("counts.mli"))
    project.write("index.ml", source("index.ml").replace("get xs i", "get xs i [@@vox.requires valid]"))
    project.write("index.mli", source("index.mli").replace(" [@@vox.requires valid]", ""))
    project.reject("index", "narrower", "V301")
    project.write("index.ml", source("index.ml"))
    project.write("index.mli", source("index.mli"))
    project.write("refused.ml", "let f x = x [@@vox.requires Foo.g]\n")
    project.reject("refused", "qualified", "V201")
    project.write("refused.ml", "let f x = x [@@vox.requires missing]\n")
    project.reject("refused", "missing", "V301")
    project.write("refused.ml", source("counts.ml").split("let correct", 1)[0]
                  + "[@@vox.requires valid]\n")
    project.reject("refused", "worker", "V301")


def witnesses(project):
    rate = source("rate.ml")
    cases = [
        ("unguarded", rate.replace("if room x then step x else x", "step x"), "precondition", "room"),
        ("stationary", rate.replace("= x + 1", "= x"), "postcondition", "advanced"),
        ("discard", """let positive x = x > 0
let keep (x : int) = x [@@vox.requires positive]
let f x = let _ = keep x in true
""", "precondition", "positive"),
        ("empty", """let valid xs i = 0 <= i && i < Iarray.length xs
let read xs i = Iarray.get xs i [@@vox.requires valid]
let get (xs : bool iarray) = read xs 0
""", "precondition", "valid"),
        ("absent", """let present (v : int option) = match v with None -> false | Some _ -> true
let read (v : int option) = match v with None -> 0 | Some x -> x
[@@vox.requires present]
let test x = read x
""", "precondition", "present"),
        ("excluded", """let never (_ : int) = false
let step x = x + 1 [@@vox.requires never]
let get x = step x
""", "precondition", "never"),
        ("worker", rate + """let batch xs =
  Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length xs)
    (fun i -> step (Iarray.get xs i))
""", "precondition", "room"),
        ("counts", source("counts.ml").replace("= Iarray.get xs i\n", "= Iarray.get xs 0\n", 1),
         "postcondition", "selected"),
    ]
    for name, code, kind, predicate in cases:
        project.write(name + ".ml", code)
        error = project.reject(name, "invalid-" + name, "V110")
        report = project.vox("diagnose", name + ".ml", "--run", status=1)
        issue, = report["diagnostics"]
        data = issue["data"]
        if (report["proof"] or issue["code"] != "V110" or data["fault"]["kind"] != kind
                or data["nativePredicate"] != dict(name=predicate, value=False)
                or data["native"] != error["observed"] or data["inputs"] != error["inputs"]):
            raise ValueError(f"inconsistent native replay for {name}")
        if name == "worker" and data["fault"]["position"] != 0:
            raise ValueError("missing failing position")
        if name == "discard" and data["native"] != dict(value=True):
            raise ValueError("unexpected return from the discarded call")
        print(name, data["inputs"], data["native"], flush=True)
    project.write("counts.ml", source("counts.ml"))
    # Replay the public result with the predicate kept private.
    project.write("discard.mli", "val f : int -> bool\n")
    issue, = project.vox("diagnose", "discard.ml", "--run", status=1)["diagnostics"]
    if "nativePredicate" in issue["data"] or issue["data"]["native"] != dict(value=True):
        raise ValueError("tried to call a hidden predicate")


def link(project, reports):
    names = tuple(reports)
    compare(project, "counts", names)
    run(project, "counts", names, "main", "32\n")
    run(project, "counts", names, "native",
        "65536 small integers, 7 endpoints, 9 batches and strings passed\n")
    one = project.vox("build", "index.ml", "-j", project.jobs)
    if one["contracts"] != reports["index"]["contracts"]:
        raise ValueError("single module lost a condition")
    project.write("vox.project.json", source("vox.project.json"))
    build = project.vox("build", ".", "-j", project.jobs)
    if build["reused"] != ["index.ml"] or build["built"] != ["rate.ml", "counts.ml"]:
        raise ValueError("inconsistent cache sharing")
    if any(build["modules"][k + ".ml"]["contracts"] != report["contracts"]
           for k, report in reports.items()):
        raise ValueError("project lost a condition")
    checked = project.vox("verify", "--project", ".")
    if checked["modules"] != build["modules"] or project.vox("build", ".", "-j", "1")["built"]:
        raise ValueError("changed project contracts")
    project.write("counts.mli", source("counts.mli").replace("[@@vox.ensures selected]", ""))
    reject(project, "V304", "verify", "--project", ".")
    project.write("counts.mli", source("counts.mli"))
    project.vox("verify", "--project", ".")
    print("Direct objects matched. Both clients passed at capacities 1, 2, 4, 8.", flush=True)


def check(project):
    for name in ("index.ml", "index.mli", "index.antt", "rate.ml", "counts.ml", "counts.mli",
                 "main.ml", "tests/native.ml"):
        shutil.copyfile(HERE / name, project.root / Path(name).name)
    reports = declarations(project)
    changes(project)
    witnesses(project)
    link(project, reports)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-contracts-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
