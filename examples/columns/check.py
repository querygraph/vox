"""Break a postcondition and an independent law, then link the corrected file."""
import json
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from programs.check import Project

SOURCE = (HERE / "columns.ml").read_text()
SPEC = (HERE / "columns.mli").read_text()
THEOREM = (HERE / "columns.antt").read_text()
CLAIM = "Code.contract_split"


def automatic(project):
    project.write("columns.ml", SOURCE)
    project.write("columns.mli", SPEC.replace(" [@@vox.law]", ""))
    preview = project.vox("model", "columns.ml", "--cases", "2")
    rule = preview["contracts"]["split"]["ensures"]
    if (preview["automatic"] != {CLAIM: "split"} or "Prim.simp" not in preview["code"]
            or rule["file"] != "columns.mli" or rule["name"] != "aligned"):
        raise ValueError("the postcondition must refer to the declared predicate")
    project.prove("columns", "aligned", [CLAIM])
    project.reject("columns", "limit", "V402", "--cases", "1")

    project.write("columns.ml", "let tail = function [] -> [] | _ :: xs -> xs\n" +
                  SOURCE.replace("value :: values\n", "tail (value :: values)\n"))
    issue = project.reject("columns", "short", "V302")
    if issue["path"] != "columns.mli" or "aligned" not in issue["goal"]:
        raise ValueError("expected to fail at the result condition")
    example = project.vox("diagnose", "columns.ml", "--run", status=1)
    bad, = example["diagnostics"]
    data = bad["data"]
    if (bad["code"] != "V110" or data["native"] != {"value": False}
            or not data["call"].startswith("Columns.aligned ") or "(Columns.split " not in data["call"]):
        raise ValueError("expected an executable postcondition failure")
    print(data["call"], "returned false.", flush=True)

    # This implementation rotates the first two keys during reconstruction.
    change = """
let join keys values =
  match keys with
  | [] -> []
  | k :: [] -> assemble [k] values
  | k :: l :: rest -> assemble (l :: k :: rest) values
"""
    project.write("columns.ml", SOURCE.replace("join keys values", "assemble keys values") + change)
    project.prove("columns", "weaker", [CLAIM])
    project.write("columns.mli", SPEC)
    project.reject("columns", "missing", "V301")
    project.write("columns.antt", THEOREM)
    if project.reject("columns", "rotated", "V302")["path"] != "columns.antt":
        raise ValueError("expected the round-trip law to fail")


def manual(project):
    project.write("columns.ml", SOURCE)
    goal = project.vox("model", "columns.ml", "--goal", "split", "--cases", "0")
    if "aligned " not in goal["goal"] or "Code.Goal_split" not in goal["template"]:
        raise ValueError("the author needs the postcondition on the actual return value")
    steps = """
proof_split : Code.Goal_split
proof_split A B [] = refl
proof_split A B ((k, v) ∷ rows) = proof_split A B rows
"""
    project.write("columns.antt", THEOREM + steps)
    saved = project.vox("prove", "columns.ml", "--out", "manual", "--cases", "0", "-j", project.jobs)
    if (saved["statements"]["proof_split"] != '"vox.Code.Goal_split"'
            or saved["written"] != {"proof_split": goal["goal"]}
            or saved != project.vox("verify", "--module", "columns.ml", "manual")):
        raise ValueError("incorrect handwritten proof record")
    project.write("columns.antt", THEOREM)


def checked(project):
    project.prove("columns", "checked", [CLAIM, "law_split"])
    project.tamper("columns", "checked")
    record = project.root / "checked" / "result.json"
    contents = record.read_bytes()
    data = json.loads(contents)
    data["contracts"]["split"]["ensures"]["uid"] += "stale"
    record.write_text(json.dumps(data))
    project.vox("verify", "--module", "columns.ml", "checked", status=1)
    record.write_bytes(contents)
    first = project.vox("build", "columns.ml", "-j", project.jobs)
    again = project.vox("build", "columns.ml", "-j", "1")
    if (first["reused"] or not again["reused"] or first["directory"] != again["directory"]
            or again["contracts"] != first["contracts"] or first["contracts"] != json.loads(contents)["contracts"]):
        raise ValueError("changed contract on local build reuse")
    project.run_plain(Path(again["directory"]), ["columns"], [
        ("main", "oak, elm, oak = 4, 2, 7\n"),
        ("native", "21845 short tables and 1024 ordered rows passed\n"),
    ])


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-columns-") as tmp:
        project = Project(Path(tmp), sys.argv[1])
        for name in ("main.ml", "tests/native.ml"):
            shutil.copyfile(HERE / name, project.root / Path(name).name)
        automatic(project)
        manual(project)
        checked(project)
