"""Try a same-typed swap, an incorrect copy and a missing list element."""
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from programs.check import Project
from station.check import reject

CLAIMS = ["Code.check_correct", "Code.check_blocked", "Code.check_unchanged",
          "proof_closed", "law_suspend", "law_transfer", "law_suspend_all"]


def source(file):
    return (HERE / file).read_text()


def summary(project):
    args = ("badge.ml", "--cases", "36")
    report = project.vox("check", *args, "-j", project.jobs)
    if not report["proof"] or report["reused"] or report["evidence"]["claims"] != CLAIMS:
        raise ValueError("missing fresh result for the record file")
    unit, = report["files"]
    owners = {fn["name"]: fn["claims"] for fn in unit["functions"]}
    if (owners["owner"] or owners["correct"][0]["origin"] != "generated"
            or owners["closed"][0]["kind"] != "proof" or owners["suspend_all"][0]["kind"] != "law"
            or owners["closed"][0]["file"] != "badge.antt"):
        raise ValueError("bad source attribution")
    build = project.vox("build", *args, "-j", "1")
    same = project.vox("check", *args, "-j", "1")
    if (not build["reused"] or build["key"] != report["key"] or same != dict(report, reused=True)
            or build["directory"] != report["evidence"]["directory"]):
        raise ValueError("inconsistent evidence between check and build")
    project.write("bare.ml", "let f x = x\n")
    for bad in [("badge.ml", "--cases", "35"), ("bare.ml",),
                ("--using", "badge.ml"), ("badge.ml", "--timeout", "3")]:
        failure = project.vox("check", *bad, status=1)
        code = failure.get("code") or failure["diagnostics"][0]["code"]
        if failure["proof"] or code not in ("V301", "V402"):
            raise ValueError("misleading file success")
    print("File checks distinguished three automatic properties, one exact proof and three laws.", flush=True)


def verify(project):
    goal = project.vox("model", "badge.ml", "--goal", "closed", "--cases", "0")
    model = project.vox("model", "badge.ml", "--cases", "36")
    result = project.vox("prove", "badge.ml", "--out", "proof", "-j", project.jobs, "--cases", "36")
    if (goal["proof"] or model["proof"] or model["code"].count(" = refl") != 36
            or result["claims"] != CLAIMS or result["kernels"] != ["new", "proved"] or result["axioms"]
            or result["written"] != {"proof_closed": goal["goal"]}
            or result["statements"]["proof_closed"] != '"vox.Code.Goal_closed"'
            or result != project.vox("verify", "--module", "badge.ml", "proof")):
        raise ValueError("inconsistent record proofs")
    decl = model["capture"]["declarations"][1]
    if [d["name"] for d in decl["labels"]] != ["owner", "role", "current", "frozen"]:
        raise ValueError("missing label identities")
    project.reject("badge", "budget", "V402", "--cases", "35")
    project.edits("badge", "proof", ["badge.ml", "badge.mli", "badge.antt", "proof/Code.antt",
                                     "proof/Lib.antt", "proof/result.json", "proof/badge.cmti",
                                     "proof/badge.cmi", "proof/badge.cmx", "proof/badge.o"])
    path = project.root / "proof/native.json"
    original = path.read_bytes()
    changed = json.loads(original)
    labels = changed["declarations"][1]["labels"]
    labels[2]["uid"] = labels[3]["uid"]
    path.write_text(json.dumps(changed))
    reject(project, "V301", "verify", "--module", "badge.ml", "proof")
    path.write_bytes(original)
    print("36 generated cases, one induction and three laws passed.", flush=True)


def break_program(project):
    text = source("badge.ml")
    for name, old, new, fn in [
        ("swapped", "{ frozen; current;", "{ frozen = current; current = frozen;", "correct"),
        ("ignored", "with frozen = true", "with frozen = false", "blocked"),
        ("lost", "with frozen = true", "with current = false; frozen = true", "unchanged"),
    ]:
        wrong = text.replace(old, new, 1)
        result = project.vox("diagnose", "badge.ml", "--stdin", "--run", text=wrong, status=1)
        issue, = result["diagnostics"]
        if (result["proof"] or issue["code"] != "V110" or issue["data"]["function"] != fn
                or issue["data"]["native"] != dict(value=False)):
            raise ValueError("no native counterexample for " + name)
        project.write("badge.ml", wrong)
        error = project.reject("badge", name, "V302")
        if error["function"] != fn or error["path"] != "badge.mli":
            raise ValueError("wrong failed property")
        print(issue["data"]["call"], "returned false.", flush=True)
    # Separate obligations about individual records cannot establish
    # preservation of order or multiplicity in the recursive function.
    project.write("badge.ml", text.replace("suspend b :: suspend_all rest", "suspend_all rest")
                  .replace("let rec suspend_all = function",
                           "let rec suspend_all (xs : 'a badge list) : 'a badge list = match xs with"))
    lost = project.reject("badge", "removed", "V302")
    if lost["path"] != "badge.antt":
        raise ValueError("expected the list law to be necessary")
    project.write("badge.ml", text)
    project.write("badge.antt", source("badge.antt").replace("proof_closed A [] = refl", "proof_closed A [] = ?"))
    hole = project.reject("badge", "hole", "V302")
    if "proof_closed" not in hole["goal"]:
        raise ValueError("expected a typed goal")
    project.write("badge.antt", source("badge.antt"))
    project.write("refused.ml", "type state = {mutable value : bool}\nlet read s = s.value\n")
    project.reject("refused", "mutable", "V201")
    project.vox("verify", "--module", "badge.ml", "proof")


def link(project):
    command = ["ocamlopt.opt", "-O3"]
    root = project.root
    direct = root / "direct"
    direct.mkdir()
    for suffix in (".mli", ".ml"):
        name = "badge" + suffix
        shutil.copyfile(root / name, direct / name)
        subprocess.run([*command, "-bin-annot", "-c", name], cwd=direct, check=True)
    first = project.vox("build", "badge.ml", "-j", project.jobs)
    second = project.vox("build", "badge.ml", "-j", "1")
    checked = Path(first["directory"])
    if first["reused"] or not second["reused"] or second["directory"] != str(checked):
        raise ValueError("inconsistent build selection")
    for suffix in (".o", ".cmi", ".cmx"):
        name = "badge" + suffix
        if (direct / name).read_bytes() != (checked / name).read_bytes():
            raise ValueError("different direct object " + name)
    for client, expected in [
        ("main", "before true false, after false\nAlice, Bob, Alice\nnew owner 42\n"),
        ("native", "12 badges and 22621 lists passed\n"),
    ]:
        subprocess.run([*command, "-I", checked, checked / "badge.cmx", client + ".ml", "-o", client],
                       cwd=root, check=True)
        answer = subprocess.check_output(["./" + client], cwd=root, text=True, timeout=30)
        if answer != expected:
            raise ValueError("unexpected output " + answer)
        print(answer.strip(), flush=True)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-records-") as tmp:
        project = Project(Path(tmp), sys.argv[1])
        for file in ("badge.ml", "badge.mli", "badge.antt", "main.ml", "tests/native.ml"):
            shutil.copyfile(HERE / file, project.root / Path(file).name)
        verify(project)
        summary(project)
        break_program(project)
        link(project)
