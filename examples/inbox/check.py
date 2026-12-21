"""Require every reached direct call to satisfy its contract."""
import json
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from programs.check import Project

SOURCE = (HERE / "inbox.ml").read_text()
SPEC = (HERE / "inbox.mli").read_text()
LAW = (HERE / "inbox.antt").read_text()
CHECKS = {"Code.contract_first": "first", "Code.calls_peek": "peek",
          "Code.check_safe": "safe", "Code.calls_suffixes": "suffixes"}


def automatic(project):
    plain = SPEC.replace(" [@@vox.law]", "")
    project.write("inbox.ml", SOURCE)
    project.write("inbox.mli", plain)
    model = project.vox("model", "inbox.ml", "--cases", "8")
    if (model["automatic"] != CHECKS or set(model["callSites"]) != {"peek", "safe", "suffixes"}
            or any([(s["name"], s["requires"]) for s in sites] != [("first", "ready")]
                   for sites in model["callSites"].values())):
        raise ValueError("unexpected proof obligations or restricted calls")
    project.prove("inbox", "auto", CHECKS)
    project.reject("inbox", "limit", "V402", "--cases", "7")

    project.write("inbox.mli", plain + "val touch : 'a list -> bool\n")
    project.write("inbox.ml", SOURCE + "let touch xs = let _ = first xs in true\n")
    issue = project.reject("inbox", "discarded", "V302")
    answer = project.vox("diagnose", "inbox.ml", "--run", status=1)
    bad, = answer["diagnostics"]
    data = bad["data"]
    if (issue["path"] != "inbox.ml" or "admit₀touch" not in issue["goal"]
            or issue["span"] != data["span"] or bad["code"] != "V110"
            or data["native"] != {"value": False} or data["inputs"] != ["[]"]
            or data["fault"] != {"kind": "precondition", "callee": "first", "predicate": "ready"}):
        raise ValueError("expected a native empty-list witness at the discarded call")
    print(data["call"], "returned false.", flush=True)

    project.write("inbox.mli", plain)
    safe = "not (ready xs) || supplied xs (first xs)"
    project.write("inbox.ml", SOURCE.replace(safe, "supplied xs (first xs) || not (ready xs)"))
    project.reject("inbox", "reversed", "V302")
    for tag, callback in (("named", "first"), ("closed", "(fun ys -> first ys)")):
        project.write("inbox.ml", SOURCE.replace("map peek", "map " + callback))
        project.reject("inbox", tag, "V201")

    # Calling first correctly says nothing about which values are retained.
    mutant = "let drop (_ : 'a) : 'a option = None\n" + SOURCE.replace(
        "first (x :: xs) ::", "let _ = first (x :: xs) in drop x ::")
    project.write("inbox.ml", mutant)
    project.prove("inbox", "weaker", CHECKS)
    project.write("inbox.mli", SPEC)
    project.reject("inbox", "missing", "V301")
    project.write("inbox.antt", LAW)
    if project.reject("inbox", "dropped", "V302")["path"] != "inbox.antt":
        raise ValueError("expected the handwritten law to catch the lost heads")


def manual(project):
    project.write("inbox.ml", SOURCE)
    goal = project.vox("model", "inbox.ml", "--goal", "peek", "--cases", "0")
    if "admit₀peek " not in goal["goal"] or "Code.Goal_peek" not in goal["template"]:
        raise ValueError("expected the generated call obligation")
    steps = """
proof_peek : Code.Goal_peek
proof_peek A [] = refl
proof_peek A (x ∷ xs) = refl
"""
    project.write("inbox.antt", LAW + steps)
    result = project.vox("prove", "inbox.ml", "--out", "manual", "--cases", "6", "-j", project.jobs)
    if (result["statements"]["proof_peek"] != '"vox.Code.Goal_peek"'
            or result["written"] != {"proof_peek": goal["goal"]}
            or result != project.vox("verify", "--module", "inbox.ml", "manual")):
        raise ValueError("handwritten proof changed the call obligation")
    project.write("inbox.antt", LAW)


def recursive(project):
    # A second match on the tail needs three cases. The predicate on
    # empty shares only the first type variable with the operation.
    project.write("queue.ml", """let ready = function [] -> false | _ :: _ -> true
let first = function [] -> None | x :: _ -> Some x [@@vox.requires ready]
let empty xs = let _ = first xs in None [@@vox.requires ready]
let rec last = function
  | [] -> None
  | x :: xs -> (match xs with [] -> Some x | _ :: _ -> last xs)
[@@vox.requires ready]
""")
    project.write("queue.antt", """from std.List use [], ◌∷◌
from std.Path use refl

proof_last : Code.Goal_last
proof_last A [] = refl
proof_last A (x ∷ []) = refl
proof_last A (x ∷ y ∷ rest) = refl
""")
    result = project.vox("prove", "queue.ml", "--out", "last", "-j", project.jobs)
    if (set(result["claims"]) != {"Code.calls_empty", "proof_last"}
            or result["statements"]["proof_last"] != '"vox.Code.Goal_last"'
            or result != project.vox("verify", "--module", "queue.ml", "last")):
        raise ValueError("missing or changed recursive call contract")


def checked(project):
    project.prove("inbox", "checked", [*CHECKS, "law_suffixes"])
    project.tamper("inbox", "checked")
    record = project.root / "checked" / "result.json"
    contents = record.read_bytes()
    data = json.loads(contents)
    del data["callSites"]["peek"]
    record.write_text(json.dumps(data))
    project.vox("verify", "--module", "inbox.ml", "checked", status=1)
    record.write_bytes(contents)
    first = project.vox("build", "inbox.ml", "-j", project.jobs)
    again = project.vox("build", "inbox.ml", "-j", "1")
    if (first["reused"] or not again["reused"] or first["directory"] != again["directory"]
            or again["callSites"] != first["callSites"] or first["callSites"] != json.loads(contents)["callSites"]):
        raise ValueError("changed call sites on local build reuse")
    project.run_plain(Path(again["directory"]), ["inbox"], [
        ("main", "-, oak, elm\noak, pine, oak\n"),
        ("native", "29524 short queues and one queue of length 1024 passed\n"),
    ])


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-inbox-") as tmp:
        project = Project(Path(tmp), sys.argv[1])
        for name in ("main.ml", "tests/native.ml"):
            shutil.copyfile(HERE / name, project.root / Path(name).name)
        automatic(project)
        manual(project)
        recursive(project)
        checked(project)
