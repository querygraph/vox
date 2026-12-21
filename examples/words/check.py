"""Use the checked native scheduler to mark starts of words in parallel."""
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from parallel.check import compare, prove, run, RUNTIME
from pools.check import POOL
from programs.check import Project

UNITS = [*RUNTIME, "aurox__Scheduler"]
RANGES = POOL + ["Code.Parallel." + name for name in (
    "partition", "scheduler_code", "ranges_safe", "inline_ranges", "fresh_ranges", "pooled_ranges")]
SOURCE = (HERE / "words.ml").read_text()
CLAIMS = ["Code.safe_begins", "Code.contract_mark", "Code.contract_direct", "Code.contract_per_item"]


def rejected(p):
    # Put a boundary between every two positions in the tiny replay.
    small = SOURCE.split("\nlet direct")[0].replace("~grain:256", "~grain:1")
    for why, old, new in [("gap", "to hi - 1", "to hi - 2"),
                          ("overlap", "to hi - 1", "to hi"),
                          ("destination", "out.(i)", "out.(0)"),
                          ("never", "out.(i) <- false", "()"),
                          ("neighbor", "out.(i) <- true", "out.(i) <- out.(0)")]:
        p.write("changed.ml", small.replace(old, new, 1))
        p.reject("changed", why, "V201")
    last = "else out.(i) <- Iarray.get blank (i - 1)"
    p.write("changed.ml", small.replace(last, "else out.(i) <- true"))
    d = p.replay("changed", "postcondition")
    if (d["native"] != dict(value=True) or d["fault"]["position"] != 1
            or d["range"] != dict(index=1, start=1, stop=2)
            or d["nativePredicate"] != dict(name="begins", value=False)):
        raise ValueError("expected a spurious second word")
    p.write("changed.ml", small.replace(last, "else out.(i) <- Iarray.get blank (i + 1)"))
    read = p.replay("changed", "bounds")
    if read["firstFailure"] != 1 or read["native"] != dict(exception="Invalid_argument"):
        raise ValueError("missed the out-of-bounds access")
    skipped, = p.vox("diagnose", "--module", "changed.ml", "--run", "--max-elements", "7",
                     status=1)["diagnostics"]
    if skipped["data"].get("skipped") != dict(elements=8, limit=7):
        raise ValueError("count the input, private storage, result and range replies")


def fresh(p):
    p.write("flags.ml", """let all (xs : int iarray) =
  let out = Array.make (Iarray.length xs) false in
  let _ = Aurox.Scheduler.map ~jobs:4 ~grain:3 (Iarray.length xs)
    (fun lo hi -> for i = lo to hi - 1 do out.(i) <- true done) in
  Iarray.of_array out
[@@vox.check]
""")
    model = p.vox("model", "flags.ml", "--goal", "all")
    p.write("flags.antt", model["template"])
    p.reject("flags", "unfinished", "V302")
    p.write("flags.antt", "from std.Path use refl\n\n" + model["template"].replace("?", "refl"))
    result = prove(p, "flags", ["proof_all"], scheduler=RANGES, units=UNITS)
    if "pool" in result["parallel"]["calls"]["all"]:
        raise ValueError("introduced a pool into a fresh batch")
    p.write("one.ml", """let () =
  List.iter (fun n ->
    let mask = Flags.all (Iarray.init n Fun.id) in
    if Iarray.length mask <> n || not (Iarray.for_all Fun.id mask) then failwith "missing")
    [0; 1; 2; 3; 4; 7; 31; 1001];
  print_endline "fresh"
""")
    run(p, "flags", ("flags",), "one", "fresh\n", units=UNITS)
    p.write("flags.ml", (p.root / "flags.ml").read_text().replace("<- true", "<- false"))
    p.reject("flags", "changed-proof", "V302")


def selections(p):
    linked = [unit + ".cmx" for unit in UNITS]
    for fn, scheduler in (("direct", []), ("per_item", POOL), ("mark", RANGES)):
        proof = p.vox("check", "words.ml", "--only", fn, "-j", p.jobs)["evidence"]
        scope = proof["selections"]["Words"]
        if (scope["included"] != ["begins", fn] or proof["linkRuntime"] != linked
                or set(proof["claims"]) != {"Code.safe_begins", "Code.contract_" + fn, *scheduler}
                or proof["kernels"] != ["new", "proved"] or proof["axioms"]):
            raise ValueError("mixed up link objects and proof scope for " + fn)
        if scheduler:
            if list(proof["parallel"]["calls"]) != [fn]:
                raise ValueError("unexpected parallel proof for " + fn)
        elif "parallel" in proof:
            raise ValueError("direct should need no scheduler theorem")
        replay = p.vox("verify", "--module", "words.ml", "--only", fn, proof["directory"])
        if replay != proof:
            raise ValueError("changed selection on replay")
    # An application can call other exports in the same native object.
    # The project links the range adapter even for a serial selection.
    p.write("subset.ml", "[@@@vox.only direct]\n" + SOURCE.replace("[@@vox.ensures_each begins]", ""))
    p.write("vox.project.json", '{"modules":["subset.ml"]}\n')
    report = p.vox("check", ".", "-j", p.jobs)
    project = p.vox("verify", "--project", ".")
    if (project["link"] != [*linked, "subset.cmx"]
            or report["checks"][0]["evidence"]["claims"] != ["Code.safe_direct"]):
        raise ValueError("wrong project link order or claims")
    p.write("outside.ml", (HERE / "main.ml").read_text().replace("Words.mark", "Subset.mark"))
    args = Path(report["project"]["directory"]) / "link.args0"
    subprocess.run(["ocamlopt.opt", "-args0", args, "outside.ml", "-o", "outside"],
                   cwd=p.root, check=True)
    output = subprocess.check_output(["./outside"], cwd=p.root, timeout=30, text=True)
    if output != "0\n4\n10\n":
        raise ValueError("the unchecked part of the native program failed")
    print("Three selections and a project link kept their separate scopes.", flush=True)


def check(p):
    for file in ("words.ml", "words.mli", "main.ml", "tests/native.ml"):
        shutil.copyfile(HERE / file, p.root / Path(file).name)
    result = prove(p, "words", CLAIMS, scheduler=RANGES, units=UNITS)
    call = result["parallel"]["calls"]["mark"]
    if (call["operation"] != "Aurox.Scheduler.map" or call["lengthParameter"] != 1
            or len(call["storage"]["writes"]) != 3
            or '"vox.Code.Parallel.Slices"' not in result["statements"]["Code.contract_mark"]
            or list(result["traversals"]["calls"]) != ["direct"]):
        raise ValueError("wrong partition or claim")
    p.edits("words", "words", ["words.ml", "words.mli", "words/Code/Parallel.antt",
                               "words/Code/Direct.antt", "words/Code/Interval.antt",
                               "words/aurox__Scheduler.cmi", "words/aurox__Scheduler.cmti",
                               "words/aurox__Scheduler.o", "words/words.o", "words/native.json"])
    compare(p, "words", ("words",), units=UNITS)
    run(p, "words", ("words",), "main", "0\n4\n10\n", units=UNITS)
    run(p, "words", ("words",), "native", "2119 boundaries passed\n", units=UNITS)
    print("2,119 inputs at each of 1, 2, 4 and 8 domains.", flush=True)
    rejected(p)
    fresh(p)
    selections(p)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-words-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
