"""Use only the installed command to prove and link a higher-order program."""
import json
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from programs.check import Project


def obligations(report):
    expected = {"map": [1], "keeps_length": [1], "twice": [1, 2], "once": [1, 2]}
    if report["callbacks"] != {
        name: dict(positions=positions, requires=["pure", "total", "deterministic"])
        for name, positions in expected.items()
    }:
        raise ValueError("wrong obligations for external callers")


def source(project):
    text = (HERE / "pipeline.ml").read_text()
    project.write("pipeline.ml", text)
    project.write("pipeline.mli", (HERE / "pipeline.mli").read_text())
    example = project.vox("model", "pipeline.ml", "--cases", "2")
    obligations(example)
    goal = project.vox("model", "pipeline.ml", "--cases", "0", "--goal", "keeps_length")
    obligations(goal)
    if (example["proof"] or example["automatic"] != {"Code.check_keeps_length": "keeps_length"}
            or "Prim.simp" not in example["code"] or "(A₀ → A₁)" not in goal["goal"]):
        raise ValueError("expected induction with an arbitrary function")
    project.reject("pipeline", "missing", "V301")
    project.write("pipeline.antt", (HERE / "pipeline.antt").read_text())
    project.reject("pipeline", "budget", "V402", "--cases", "1")

    project.write("pipeline.ml", text.replace("f x :: map f xs", "f x :: f x :: map f xs"))
    issue = project.reject("pipeline", "doubled", "V302")
    if issue.get("function") != "keeps_length":
        raise ValueError("the automatic check should reject a program that duplicates elements")
    failure = project.vox("diagnose", "pipeline.ml", "--run", status=1)
    witness, = failure["diagnostics"]
    if witness["code"] != "V110" or "fun " not in witness["data"]["call"]:
        raise ValueError("expected a concrete callback counterexample")
    print(witness["data"]["call"], "returned false.", flush=True)

    # This version keeps the length. It exchanges the first two outputs.
    swap = """let reorder = function
  | [] -> []
  | x :: [] -> x :: []
  | x :: y :: xs -> y :: x :: xs

"""
    source = text.replace("let once ", swap + "let once ")
    project.write("pipeline.ml", source.replace("g (f x)) xs", "g (f x)) (reorder xs)"))
    issue = project.reject("pipeline", "incorrect", "V302")
    if issue["path"] != "pipeline.antt":
        raise ValueError("expected the fusion law to reject the edited implementation")
    for name, change in [("effect", 'if true then g (f x) else failwith "stop"'),
                         ("escape", "let _ = ref x in g (f x)")]:
        project.write("pipeline.ml", text.replace("g (f x)", change))
        project.reject("pipeline", name, "V201")
    project.write("pipeline.ml", text)


def exact_goal(project):
    text = (HERE / "pipeline.antt").read_text()
    proof = """
proof_keeps_length : Code.Goal_keeps_length
proof_keeps_length A B f [] = refl
proof_keeps_length A B f (x ∷ xs) = proof_keeps_length A B f xs
"""
    project.write("pipeline.antt", text + proof)
    result = project.vox("prove", "pipeline.ml", "--cases", "0", "--out", "manual", "-j", project.jobs)
    if (result["statements"]["proof_keeps_length"] != '"vox.Code.Goal_keeps_length"'
            or result != project.vox("verify", "--module", "pipeline.ml", "manual")):
        raise ValueError("changed goal under manual induction")
    obligations(result)
    project.write("pipeline.antt", text)


def replay(project):
    project.prove("pipeline", "verified", ["Code.check_keeps_length", "law_once"])
    file = project.root / "verified" / "result.json"
    contents = file.read_bytes()
    report = json.loads(contents)
    obligations(report)
    del report["callbacks"]
    file.write_text(json.dumps(report))
    project.vox("verify", "--module", "pipeline.ml", "verified", status=1)
    file.write_bytes(contents)
    project.tamper("pipeline", "verified")

    first = project.vox("build", "pipeline.ml", "-j", project.jobs)
    obligations(first)
    project.write("vox.project.json", '{"modules":["pipeline.ml"]}\n')
    linked = project.vox("build", ".", "-j", project.jobs)
    if first["reused"] or linked.pop("built") or linked.pop("recompiled") or linked.pop("reused") != ["pipeline.ml"]:
        raise ValueError("the project should reuse the single checked module")
    obligations(linked["modules"]["pipeline.ml"])
    if linked != project.vox("verify", "--project", "."):
        raise ValueError("changed project conditions")
    project.run_plain(Path(linked["directory"]), ["pipeline"], [
        ("main", "off, on, on\n"),
        ("native", "29524 short lists and one list of length 1024 with both defaults passed\n"),
    ], project=True)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-pipeline-") as tmp:
        project = Project(Path(tmp), sys.argv[1])
        for name in ("main.ml", "tests/native.ml"):
            shutil.copyfile(HERE / name, project.root / Path(name).name)
        source(project)
        exact_goal(project)
        replay(project)
