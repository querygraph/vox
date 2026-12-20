"""Check the Guide's signed arithmetic with an installed command."""
import json
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from parallel.check import compare, prove, run
from programs.check import Project

ADJUST = ["Code.safe_add", "Code.safe_reverse", "Code.safe_plus", "Code.safe_minus",
          "Code.check_undo", "Code.safe_shift", "Code.check_monotone"]


def scalar(project, name, claims, support=("Machine", "Digits", "Linear")):
    source = name + ".ml"
    model = project.vox("model", source)
    out = project.root / name
    result = project.vox("prove", source, "--out", name, "-j", project.jobs)
    if (model["proof"] or model["target"] != result["target"] or model["wraps"] != result["wraps"]
            or set(model["support"]) != {"Code/" + m + ".antt" for m in support}
            or any((out / p).read_text() != s for p, s in model["support"].items())
            or not (out / "Code.antt").read_text().startswith(model["code"])
            or result["format"] != "vox-machine-1" or result["claims"] != claims
            or result["axioms"] or result["kernels"] != ["new", "proved"]
            or result != project.vox("verify", "--module", source, name)):
        raise ValueError("inconsistent arithmetic proof")
    print(name, "passed", ", ".join(result["claims"]), flush=True)
    return result


def handwritten(project):
    missing = project.reject("share", "gap", "V302")
    if "inputs" in missing:
        raise ValueError("fractional solution presented as an integer counterexample")
    goal = project.vox("model", "share.ml", "--goal", "indivisible")
    if "Code.Goal_indivisible" not in goal["template"] or "Digits.maximum" not in goal["goal"]:
        raise ValueError("missing target facts in the manual proof")
    project.write("share.antt", goal["template"])
    project.reject("share", "hole", "V302")
    proof = (HERE / "share.antt").read_text()
    project.write("share.antt", proof.replace("antisymmetric a c", "antisymmetric c a"))
    project.reject("share", "backwards", "V302")
    project.write("share.antt", proof)
    result = scalar(project, "share", ["proof_indivisible"])
    if result["statements"]["proof_indivisible"] != '"vox.Code.Goal_indivisible"':
        raise ValueError("changed the manual goal")
    project.edits("share", "share", ["share.antt", "share/Lib.antt", "share/Code.antt"])


def arithmetic(project):
    scalar(project, "window", ["Code.safe_get", "Code.safe_clamp", "Code.check_byte"])
    result = prove(project, "adjust", ADJUST)
    if [x["operation"] for x in result["wraps"]] != ["add", "sub"]:
        raise ValueError("missing modular arithmetic")
    code = (project.root / "adjust/Code.antt").read_text()
    for term in ("Linear.finish", "Digits.positive", "Digits.minimum", "Digits.maximum",
                 "Checked.wrapAdd", "Checked.wrapSub"):
        if term not in code:
            raise ValueError("expected " + term)
    files = ["adjust.ml", "adjust.mli"]
    files.extend("adjust/" + p for p in [*result["native"], *result["modules"], *result["sources"],
                                         "log", "result.json", "native.json"])
    project.edits("adjust", "adjust", files)
    path = project.root / "adjust/native.json"
    data = path.read_bytes()
    try:
        report = json.loads(data)
        report["intBits"] = 31
        path.write_text(json.dumps(report))
        project.vox("verify", "--module", "adjust.ml", "adjust", status=1)
    finally:
        path.write_bytes(data)
    project.vox("verify", "--module", "adjust.ml", "adjust")
    print("Rejected", len(files) + 4, "arithmetic source, target and evidence changes.", flush=True)


def native(project):
    callers = ["window", "adjust", "share"]
    compare(project, "adjust", callers)
    shutil.copyfile(HERE / "tests/native.ml", project.root / "native.ml")
    run(project, "adjust", callers, "main", "middle 42, ends saturated true, no half true\n")
    run(project, "adjust", callers, "native", "65536 pairs, 12096 windows, 42 batches\n")
    print("Direct objects match. 65536 pairs, 12096 windows and 42 batches at 1, 2, 4, 8.", flush=True)


def witnesses(project):
    window = (HERE / "window.ml").read_text().replace("i < len", "i <= len")
    for name, source, kind, operation in [
        ("guard", (HERE / "guard.ml").read_text(), "overflow", "+"),
        ("past", window, "bounds", None),
        ("lost", "let ok x y = x + y - y = x [@@vox.check]", "overflow", "+"),
        ("wrap", "let inc x y = y < 0 || (x + y [@vox.wrap]) >= x [@@vox.check]", "property", None),
        ("reverse", "let reverse x = -x", "overflow", "~-"),
        ("constant", "let smaller x = x - 0x1234", "overflow", "-"),
    ]:
        project.write(name + ".ml", source)
        issue = project.reject(name, "bad-" + name, "V110")
        check = project.vox("diagnose", "--module", name + ".ml", "--run", status=1)
        data = check["diagnostics"][0]["data"]
        fault = data["fault"]
        if (issue["fault"] != fault or issue["inputs"] != data["inputs"] or data["native"] != data["observed"]
                or fault["kind"] != kind or fault.get("operator") != operation):
            raise ValueError("inconsistent counterexample for " + name)
        if name == "guard" and data["native"] != {"value": True}:
            raise ValueError("overflow should defeat this guard")
        print("Replayed", name, data["native"], flush=True)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-signed-") as tmp:
        project = Project(Path(tmp), sys.argv[1])
        project.env.pop("OCAMLPARAM", None)
        for filename in ("window.ml", "adjust.ml", "adjust.mli", "share.ml", "main.ml"):
            shutil.copyfile(HERE / filename, project.root / filename)
        handwritten(project)
        arithmetic(project)
        native(project)
        witnesses(project)
