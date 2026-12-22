"""Inspect exact option contracts and run the actual linked objects."""
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from arithmetic.check import scalar
from parallel.check import compare, prove, SCHEDULER
from programs.check import Project
from station.check import reject

LOOKUP = ["Code.safe_lookup", "Code.safe_present", "Code.check_exact", "Code.check_advances",
          "Code.safe_next", "Code.check_safe", "proof_step", "law_lookup"]
CELL = ["Code.safe_inside", "Code.check_same"]
WORKERS = ["Code.safe_bump", "Code.safe_batch", "Code.check_correct", "Code.safe_require"]
SUPPORT = ("Machine", "Choice")


def source(name):
    return (HERE / name).read_text()


def lookup(project):
    goal = project.vox("model", "lookup.ml", "--goal", "step")
    if goal["proof"] or goal["goal"].count("Choice.valid") != 2:
        raise ValueError("expected a bound on every present input and output")
    result = scalar(project, "lookup", LOOKUP, SUPPORT)
    if (result["written"] != {"proof_step": goal["goal"]}
            or result["statements"]["proof_step"] != '"vox.Code.Goal_step"'
            or '"std.Option.some"' not in result["statements"]["law_lookup"]):
        raise ValueError("expected both the exact step and the public value law")
    project.edits("lookup", "lookup", ["lookup.ml", "lookup.mli", "lookup.antt",
                  "lookup/Code/Choice.antt", "lookup/Code.antt", "lookup/Lib.antt",
                  "lookup/native.json", "lookup/result.json", "lookup/lookup.cmti", "lookup/lookup.o"])
    proof = source("lookup.antt")
    project.write("lookup.antt", proof.replace("proof_step lo hi _ _ none _ = tt",
                                                "proof_step lo hi _ _ none _ = ?"))
    hole = project.reject("lookup", "hole", "V302")
    if hole["path"] != "lookup.antt" or "proof_step" not in hole["goal"]:
        raise ValueError("wrong location for the unfinished step")

    # Returning the first cell is in bounds on every successful call.
    # The public value law, alone, specifies *which* cell comes back.
    project.write("lookup.ml", source("lookup.ml").replace("Iarray.get xs i", "Iarray.get xs 0"))
    project.write("lookup.antt", proof.split("law_lookup :", 1)[0])
    project.reject("lookup", "no-value-law", "V301")
    project.write("lookup.mli", source("lookup.mli").replace(" [@@vox.law]", ""))
    weaker = project.vox("prove", "lookup.ml", "--out", "first", "-j", project.jobs)
    if (weaker["claims"] != LOOKUP[:-1] or weaker["axioms"]
            or weaker["kernels"] != ["new", "proved"]):
        raise ValueError("the weaker law should admit the in-bounds but incorrect lookup")
    project.write("lookup.mli", source("lookup.mli"))
    project.write("lookup.antt", proof)
    issue = project.reject("lookup", "first-element", "V302")
    if issue["path"] != "lookup.antt" or issue["span"][0][0] < 14:
        raise ValueError("the value law must reject a change of index")
    project.write("lookup.ml", source("lookup.ml"))
    project.vox("verify", "--module", "lookup.ml", "lookup")
    print("The public value law caught a safe lookup at the wrong index.", flush=True)


def arrays(project):
    result = scalar(project, "cell", CELL, SUPPORT)
    text = (project.root / "cell/Code.antt").read_text()
    if ("Choice.valid" not in result["statements"][CELL[1]]
            or any("Choice." + f not in text for f in ("observe", "different", "agree"))):
        raise ValueError("missing optional cell guarantees")
    readings = prove(project, "readings", WORKERS)
    if ("Choice.valid" not in readings["statements"][WORKERS[1]]
            or not readings["parallel"]["calls"]["correct"]["requiresTrue"]
            or not readings["parallel"]["calls"]["require"]["failures"]):
        raise ValueError("unexpected bounds, Boolean or failure condition")
    project.edits("readings", "readings", ["readings/Code/Choice.antt", "readings/Code/Checked.antt",
                                            "readings/Code/Parallel.antt", "readings/readings.cmx"])
    project.write("bits.ml", source("cell.ml").replace("int option", "bool option"))
    scalar(project, "bits", CELL, SUPPORT)
    project.write("extra.ml", """let nothing (_ : int) : 'a option = None
let test x = match (nothing x : int option) with None -> true | Some _ -> false
[@@vox.check]
let pick (x : int option) (y : int option) = match x with None -> y | Some _ -> x
let keep x y = match pick x y with
  | Some _ -> true
  | None -> (match y with Some _ -> false | None -> true)
[@@vox.check]
""")
    scalar(project, "extra", ["Code.safe_nothing", "Code.check_test", "Code.safe_pick", "Code.check_keep"], SUPPORT)
    project.reject("extra", "too-small", "V402", "--cases", "3")


def witnesses(project):
    bad_worker = source("readings.ml").replace("x < max_int then Some", "x <= max_int then Some", 1)
    # Exercise the worker itself before any helper can fail separately.
    worker = """let batch a =
  Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length a)
    (fun i -> match Iarray.get a i with None -> None | Some x -> Some (x + 1))"""
    for name, code, kind, tag in [
        ("payload", "let f = function None -> None | Some x -> Some (x + 1)", "overflow", "Some"),
        ("discard", "let f x = let _ = Some (x + 1) in None", "overflow", "None"),
        ("keep", "let f x y = let _ = x + 1 in Some y", "overflow", "Some"),
        ("missing", "let f = function None -> false | Some x -> x <= max_int [@@vox.check]", "property", None),
        ("index", "let f a i = if i >= 0 && i <= Iarray.length a then Some (Iarray.get a i) else None",
         "bounds", None),
        ("array", "let f a = if Iarray.length a = 0 then None else "
         "match Iarray.get a 0 with None -> None | Some i -> Some (i + 1)", "overflow", "Some"),
        ("absent", "let f a = Iarray.length a = 0 || (match Iarray.get a 0 with None -> false | "
         "Some x -> x <= max_int) [@@vox.check]", "property", None),
        ("helper", bad_worker, "overflow", "Some"),
        ("worker", worker, "overflow", "Some"),
    ]:
        project.write(name + ".ml", code + "\n")
        problem = project.reject(name, "wrong-" + name, "V110")
        report = project.vox("diagnose", name + ".ml", "--run", status=1)
        issue, = report["diagnostics"]
        actual = issue["data"]
        if (report["proof"] or issue["code"] != "V110" or actual["fault"]["kind"] != kind
                or actual["native"] != problem["observed"] or actual["inputs"] != problem["inputs"]):
            raise ValueError(f"inconsistent native replay of {name}")
        if tag and actual["native"]["value"]["tag"] != tag:
            raise ValueError("wrong returned option")
        if name == "worker" and actual["fault"]["position"] != 0:
            raise ValueError("expected the first position to be unsafe")
        print(name, actual["inputs"], actual["native"], flush=True)


def boundaries(project):
    # With no machine operation, this is a function over data. Ask
    # for a law about the outer constructor before expecting a proof.
    identity = "let keep (x : int option option) = x\n"
    project.write("tags.ml", identity)
    project.reject("tags", "no-claim", "V301")
    project.write("tags.ml", identity + """let present (x : int option option) =
  match x with None -> false | Some _ -> true
let same x = present (keep x) = present x [@@vox.check]
""")
    project.prove("tags", "tags", ["Code.check_same"])

    # A wildcard covers the missing constructor. The addition still
    # needs its own bound, and the nested array is a machine input.
    project.write("wild.ml", "let f x = match x with Some i -> i + 1 | _ -> 0\n")
    project.replay("wild", "overflow")
    project.write("wild.ml", "let f x = match x with Some i when i < max_int -> i + 1 | _ -> 0\n")
    scalar(project, "wild", ["Code.safe_f"], SUPPORT)
    for name, code in [
        ("nested", "let f (xs : int option option iarray) i = "
         "if 0 <= i && i < Iarray.length xs then Iarray.get xs i else None"),
        ("misplaced", "let f x = match x with Some i when i < max_int -> i + 1 | _ -> 0 | Some i -> i"),
        ("partial", "let f = function Some x -> x + 1"),
        ("wrong", "let f i = Some (i + 1) [@@vox.check]"),
    ]:
        project.write("unsupported.ml", code + "\n")
        project.reject("unsupported", name, "V201")


def link(project):
    compare(project, "readings", ("lookup", "cell", "readings"))
    project.write("vox.project.json", source("vox.project.json"))
    result = project.vox("build", ".", "-j", project.jobs)
    claims = {k: v["claims"] for k, v in result["modules"].items()}
    if (claims != {"lookup.ml": LOOKUP, "cell.ml": CELL, "readings.ml": WORKERS + SCHEDULER}
            or result["built"] != ["lookup.ml", "cell.ml", "readings.ml"]):
        raise ValueError("bad project selection")
    directory = Path(result["directory"])
    verified = project.vox("verify", "--project", ".")
    if verified["directory"] != str(directory) or project.vox("build", ".", "-j", "1")["built"]:
        raise ValueError("unexpected project result")
    for client, answer in [("main", "42, absent, absent\n42\nabsent\nabsent\n"),
                           ("native", "40 indices, 320 pairs, 10 batches and both error orders passed\n")]:
        subprocess.run(["ocamlopt.opt", "-O3", "-args0", directory / "link.args0",
                        client + ".ml", "-o", client], cwd=project.root, check=True)
        for jobs in [1, 2, 4, 8]:
            out = subprocess.check_output(["./" + client], text=True, cwd=project.root,
                                          env=dict(project.env, LEANOX_MAX_DOMAINS=str(jobs)), timeout=60)
            if out != answer:
                raise ValueError(f"wrong output at capacity {jobs}")
    project.write("lookup.antt", source("lookup.antt") + "-- stale\n")
    reject(project, "V304", "verify", "--project", ".")
    project.write("lookup.antt", source("lookup.antt"))
    project.vox("verify", "--project", ".")
    print("Direct objects matched. Both native clients passed at 1, 2, 4, 8.", flush=True)


def check(project):
    for file in ("lookup.ml", "lookup.mli", "lookup.antt", "cell.ml", "readings.ml", "main.ml", "tests/native.ml"):
        shutil.copyfile(HERE / file, project.root / Path(file).name)
    lookup(project)
    arrays(project)
    boundaries(project)
    witnesses(project)
    link(project)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-optional-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
