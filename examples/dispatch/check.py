"""The stock protocol has a typed public boundary and two real clients."""
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from arithmetic.check import scalar
from parallel.check import compare, SCHEDULER
from programs.check import Project
from station.check import reject

SHELF = ["Code.safe_within", "Code.safe_empty", "Code.safe_ready", "Code.safe_shipped",
         "Code.contract_ship", "proof_take"]
CATALOG = ["Code.safe_find", "Code.safe_available", "Code.check_exact", "law_find"]
DISPATCH = ["Code.safe_reserve", "Code.safe_batch", "Code.check_correct", "Code.safe_require"] + SCHEDULER
USING = ("--using", "shelf.ml")


def source(name):
    return (HERE / name).read_text()


def prove(project, name, expected, operations):
    args = (name + ".ml", *USING)
    model = project.vox("model", *args)
    result = project.vox("prove", *args, "--out", name, "-j", project.jobs)
    folder = project.root / name
    shelf = folder / "libraries/Shelf"
    library = json.loads((shelf / "result.json").read_text())
    used = result["libraries"]["Shelf"]
    claim = library["statements"]["Code.contract_ship"]
    if (result["format"] != "vox-machine-graph-1" or model["proof"] or model["libraries"] != result["libraries"]
            or used["file"] != "shelf.ml" or [d["name"] for d in used["operations"]] != operations
            or result["claims"] != expected or result["kernels"] != ["new", "proved"] or result["axioms"]
            or library["claims"] != [*SHELF, "keeps_ship"] or library["offers"] != result["relies"]
            or library["statements"]["proof_take"] != '"vox.Code.Goal_take"'
            or any('"vox.Code.' + k + '"' not in claim for k in ("ship", "ready", "shipped"))
            or any((folder / name).read_text() != text or (shelf / name).read_text() != text
                   for name, text in model["interfaces"].items())
            or not (folder / "Code.antt").read_text().startswith(model["code"])
            or any((folder / p).read_text() != code for p, code in model["support"].items())
            or result != project.vox("verify", "--module", *args, name)):
        raise ValueError("inconsistent provider, caller or proof")
    if name == "dispatch" and "Checked.require (Of_Shelf." not in model["code"]:
        raise ValueError("the worker has no import precondition")
    for ext in ("cmx", "cmi", "o"):
        file = "shelf." + ext
        if (project.root / "shelf" / file).read_bytes() != (folder / file).read_bytes():
            raise ValueError("different provider in " + name)
    print(name, len(expected), "claims passed with", ", ".join(operations), flush=True)
    return result


def changes(project):
    for name, paths in [
        ("catalog", ["shelf.ml", "shelf.mli", "shelf.antt", "catalog.mli", "catalog.antt",
                     "catalog/Interface.antt", "catalog/Interface/Of_Shelf.antt",
                     "catalog/libraries/Shelf/Code/Contract.antt", "catalog/libraries/Shelf/Interface/Of_Shelf.antt",
                     "catalog/libraries/Shelf/result.json", "catalog/Code.antt",
                     "catalog/shelf.cmti", "catalog/shelf.cmx", "catalog/catalog.o"]),
        ("dispatch", ["dispatch.ml", "dispatch/libraries/Shelf/Code/Checked.antt", "dispatch/Code/Checked.antt",
                      "dispatch/Code/Parallel.antt", "dispatch/shelf.o", "dispatch/dispatch.cmx"]),
    ]:
        project.edits(name, name, paths, *USING)
    for name, law in (("shelf", "proof_take"), ("catalog", "law_find")):
        file = name + ".antt"
        project.write(file, source(file).split("=\n", 1)[0] + "= ?\n")
        hole = project.reject("catalog", "hole-" + name, "V302", *USING)
        if hole["path"] != file or law not in hole["goal"]:
            raise ValueError("wrong location for " + law)
        project.write(file, source(file))
    project.write("shelf.ml", source("shelf.ml").replace("ship stock = stock - 1", "ship (stock : int) = stock"))
    problem = project.reject("catalog", "stationary", "V110", *USING)
    if problem["path"] != "shelf.ml" or problem["fault"]["kind"] != "postcondition":
        raise ValueError("an unused broken promise was ignored")
    project.write("shelf.ml", source("shelf.ml"))
    file = project.root / "catalog/result.json"
    original = file.read_bytes()
    changed = json.loads(original)
    changed["libraries"]["Shelf"]["operations"][0]["uid"] = "different"
    file.write_text(json.dumps(changed))
    reject(project, "V301", "verify", "--module", "catalog.ml", *USING, "catalog")
    file.write_bytes(original)


def wrong_calls(project):
    for name, body, predicate in [
        ("zero", "let f x = Shelf.ship x", "ready"),
        ("guard", "let ready x = x >= 0\nlet f x = if ready x then Shelf.ship x else x", "ready"),
        ("discard", "let f x = let _ = Shelf.ship x in true", "ready"),
        ("over", "let f (a : int iarray) = Shelf.take a (Iarray.length a)", "within"),
        ("worker", """let f xs =
  Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length xs)
    (fun i -> Shelf.ship (Shelf.take xs i))""", "ready"),
        ("past", """let f (xs : int iarray) =
  Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length xs)
    (fun i -> Shelf.take xs (i + 1))""", "within"),
    ]:
        project.write(name + ".ml", body + "\n")
        problem = project.reject(name, "wrong-" + name, "V110", *USING)
        report = project.vox("diagnose", name + ".ml", *USING, "--run", status=1)
        issue, = report["diagnostics"]
        data = issue["data"]
        if (issue["code"] != "V110" or data["fault"]["kind"] != "precondition"
                or data["fault"]["unit"] != "Shelf" or data["inputs"] != problem["inputs"]
                or data["nativePredicate"] != dict(name="Shelf." + predicate, value=False)
                or data["native"] != problem["observed"]):
            raise ValueError("inconsistent replay for " + name)
        if name in ("worker", "past") and data["fault"]["position"] != 0:
            raise ValueError("wrong worker")
        print(name, data["inputs"], data["native"], flush=True)
    report = project.vox("diagnose", "past.ml", *USING, "--run", "--max-elements", "0", status=1)
    problem = report["diagnostics"][0]["data"]
    if "native" in problem or problem.get("skipped", {}).get("elements") != 2:
        raise ValueError("ignored the native allocation budget")


def link(project, build):
    directory = Path(build["directory"])
    if (build["link"].count("shelf.cmx") != 1 or project.vox("verify", "--project", ".")["modules"]
            != build["modules"]):
        raise ValueError("inconsistent shared library")
    for client, answer in [("main", "ink, 3 left\npaper unavailable\nclips, 0 left\n"),
                           ("native", "stock updates, catalog and exception order passed\n")]:
        subprocess.run(["ocamlopt.opt", "-O3", "-args0", directory / "link.args0",
                        client + ".ml", "-o", client], cwd=project.root, check=True)
        for jobs in [1, 2, 4, 8]:
            output = subprocess.check_output(["./" + client], cwd=project.root, text=True,
                                             env=dict(project.env, LEANOX_MAX_DOMAINS=str(jobs)), timeout=60)
            if output != answer:
                raise ValueError(f"unexpected {client} output at capacity {jobs}")


def share(project, catalog, dispatch):
    compare(project, "dispatch", ("shelf", "catalog", "dispatch"))
    first = project.vox("build", "catalog.ml", *USING, "-j", project.jobs)
    summary = project.vox("check", "catalog.ml", *USING, "-j", "1")
    supplied, = summary["libraries"]
    library, = supplied["files"]
    client, = summary["files"]
    hidden = next(fn for fn in library["functions"] if fn["name"] == "empty")
    names = [fn["name"] for fn in client["functions"] if fn["claims"]]
    if (not summary["reused"] or first["key"] != summary["key"] or hidden["public"]
            or library["unit"] != "Shelf" or names != ["find", "available", "exact"]):
        raise ValueError("file check mixed up the two units")
    if first["libraries"] != catalog["libraries"]:
        raise ValueError("missing library contract on a build")
    project.write("vox.project.json", source("vox.project.json"))
    original = project.vox("build", ".", "-j", project.jobs)
    if (original["built"] != ["dispatch.ml"] or original["reused"] != ["shelf.ml", "catalog.ml"]
            or original["modules"]["dispatch.ml"]["libraries"] != dispatch["libraries"]):
        raise ValueError("missing dependency or reuse")
    link(project, original)
    other = source("shelf.ml").replace("ship stock = stock - 1", "ship stock = if stock = 1 then 0 else stock - 1")
    project.write("shelf.ml", other)
    reject(project, "V304", "verify", "--project", ".")
    updated = project.vox("build", ".", "-j", project.jobs)
    if (updated["built"] != ["shelf.ml", "catalog.ml", "dispatch.ml"]
            or updated["recompiled"] != ["catalog.ml", "dispatch.ml"] or updated["native"] == original["native"]):
        raise ValueError("the provider replacement was lost")
    link(project, updated)
    project.write("shelf.ml", source("shelf.ml"))
    restored = project.vox("build", ".", "-j", "1")
    if restored["built"] or original["directory"] != restored["directory"]:
        raise ValueError("expected reuse after restoring the library")
    project.vox("verify", "--project", ".")
    print("Two providers and two native clients passed at capacities 1, 2, 4, 8.", flush=True)


def literals(project):
    # A provider and its caller must give the same meaning to
    # repeated binary constants, even when both modules use them.
    project.write("crate.ml", """let room x = x <= max_int - 5
let more x = x + 5
""")
    project.write("crate.mli", """val room : int -> bool
val more : int -> int [@@vox.requires room]
""")
    project.write("cart.ml", """let f x = if Crate.room x then Crate.more x else x
let expected x = x > max_int - 5 || f x = x + 5 [@@vox.check]
""")
    args = ["cart.ml", "--using", "crate.ml"]
    proof = project.vox("prove", *args, "-j", project.jobs, "--out", "cart")
    if (proof != project.vox("verify", "--module", *args, "cart")
            or proof["kernels"] != ["new", "proved"] or proof["axioms"]
            or "Code.check_expected" not in proof["claims"]):
        raise ValueError("failed to share a signed literal across the two units")
    print("Shared literal 5 checked across both modules", flush=True)


def check(project):
    for name in ("shelf.ml", "shelf.mli", "shelf.antt", "catalog.ml", "catalog.mli",
                 "catalog.antt", "dispatch.ml", "main.ml", "tests/native.ml"):
        shutil.copyfile(HERE / name, project.root / Path(name).name)
    scalar(project, "shelf", SHELF, ("Machine", "Contract"))
    catalog = prove(project, "catalog", CATALOG, ["within", "take", "ready"])
    dispatch = prove(project, "dispatch", DISPATCH, ["take", "ready", "ship"])
    changes(project)
    wrong_calls(project)
    share(project, catalog, dispatch)
    literals(project)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-dispatch-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
