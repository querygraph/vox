"""Install and run the cursor. The driver itself has no AnTT dependencies."""
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from programs.check import Project

SAFE = ["advance", "retreat", "next", "cycle", "previous"]
CLAIMS = {"Code.safe_" + n for n in SAFE} | {
    "Code.check_forward", "Code.check_reversible", "law_advance"}


def counter(project):
    model = project.vox("model", "counter.ml")
    result = project.vox("prove", "counter.ml", "--out", "counted", "-j", project.jobs)
    if (model["proof"] or model["required"] or result["kernels"] != ["new", "proved"]
            or result["axioms"] or result["claims"] != ["Code.safe_advance", "Code.check_forward"]
            or result != project.vox("verify", "--module", "counter.ml", "counted")):
        raise ValueError("unexpected first example")
    subprocess.run(["ocamlopt", "-I", "counted", "counted/counter.cmx", "launch.ml", "-o", "counter"],
                   cwd=project.root, check=True)
    actual = subprocess.check_output(["./counter"], cwd=project.root, text=True)
    if actual != "41 becomes 42\nstays at the limit = true\n":
        raise ValueError(f"wrong output for the counter: {actual}")
    print(actual, end="", flush=True)
    source = (HERE / "counter.ml").read_text()
    stopped = source.replace("then i + 1", "then i")
    project.write("counter.ml", stopped)
    weak = project.vox("check", "counter.ml", "-j", project.jobs)
    if weak["evidence"]["claims"] != result["claims"]:
        raise ValueError("a stationary counter should still pass both weak checks")

    rule = "let moves i = i = max_int || advance i = i + 1\n[@@vox.check]\n"
    project.write("counter.ml", stopped + rule)
    rejected = project.vox("check", "counter.ml", "-j", project.jobs, status=1)
    issue, = rejected["diagnostics"]
    witness, = project.vox("diagnose", "--module", "counter.ml", "--run", status=1)["diagnostics"]
    if (issue["inputs"] != [0] or issue["function"] != "moves" or issue["code"] != "V110"
            or witness["data"]["inputs"] != [0] or witness["data"]["native"] != {"value": False}):
        raise ValueError("missed the stationary counter")
    project.write("counter.ml", source + rule)
    moves = project.vox("check", "counter.ml", "-j", project.jobs)
    if moves["evidence"]["claims"] != [*result["claims"], "Code.check_moves"]:
        raise ValueError("missing movement theorem")
    print("The two original claims allowed a stationary counter. The third rejected it at zero.")


def cursor(project):
    model = project.vox("model", "cursor.ml")
    result = project.vox("prove", "cursor.ml", "--out", "checked", "-j", project.jobs)
    folder = project.root / "checked"
    if (model["proof"] or model["required"] != ["law_advance"]
            or model["target"] != result["target"] or model["wraps"] != result["wraps"]
            or [m["operation"] for m in result["wraps"]] != ["inc", "dec"]
            or not (folder / "Code.antt").read_text().startswith(model["code"])
            or model["support"]["Code/Machine.antt"] != (folder / "Code/Machine.antt").read_text()
            or set(model["automatic"]) != CLAIMS - {"law_advance"}
            or result["format"] != "vox-machine-1" or result["kernels"] != ["new", "proved"]
            or result["axioms"] or set(result["claims"]) != CLAIMS
            or result != project.vox("verify", "--module", "cursor.ml", "checked")):
        raise ValueError("invalid model, checked program, statements or replay")
    print("Both kernels checked seven generated proofs and one stronger law.", flush=True)
    project.run_native("checked", ["cursor"], "65536 cursor checks passed\n")
    files = ["cursor.ml", "cursor.mli", "cursor.antt"]
    files.extend("checked/" + k for k in [*result["native"], *result["modules"],
                                         *result["sources"], "native.json", "result.json", "log"])
    project.edits("cursor", "checked", files)
    for file in ["native.json", "result.json"]:
        path = folder / file
        old = path.read_bytes()
        try:
            for key in ("arrayLimit", "intBits"):
                data = json.loads(old)
                data.get("target", data)[key] -= 1
                path.write_text(json.dumps(data))
                project.vox("verify", "--module", "cursor.ml", "checked", status=1)
        finally:
            path.write_bytes(old)
    project.vox("verify", "--module", "cursor.ml", "checked")
    print(f"Rejected {len(files)} edits and four target changes.", flush=True)
    proof = (HERE / "cursor.antt").read_text()
    project.write("cursor.antt", proof.replace("step i, same", "same i, same"))
    err = project.reject("cursor", "changed-law", "V302")
    if err["path"] != "cursor.antt" or err["span"][0][0] != 9:
        raise ValueError(f"expected a diagnostic on the altered law: {err}")
    project.write("cursor.antt", proof)
    project.reject("cursor", "budget", "V402", "--cases", "1")


def arrays(project):
    result = project.vox("prove", "arrays.ml", "--out", "arrays", "-j", project.jobs)
    claims = {"Code.safe_lookup", "Code.safe_follow", "Code.check_same_slot",
              "Code.check_same_tag", "Code.safe_with_sentinel"}
    extra = '("std.Int.suc_ℤ" cap₀) hi₀'
    if (result["kernels"] != ["new", "proved"] or result["axioms"]
            or set(result["claims"]) != claims
            or extra not in result["statements"]["Code.safe_with_sentinel"]
            or extra in result["statements"]["Code.safe_lookup"]
            or result != project.vox("verify", "--module", "arrays.ml", "arrays")):
        raise ValueError("invalid array proofs or target hypotheses")
    print("Checked nested reads, equal cells and the target array limit.", flush=True)


def choice(project):
    # Supplying a term can change how we prove a claim, never its type.
    proof = (project.root / "choice.antt").read_text()
    (project.root / "choice.antt").unlink()
    problem = project.reject("choice", "need-choice", "V302")
    if "inputs" in problem or "--goal covered" not in problem["message"]:
        raise ValueError(f"expected an open goal with a template: {problem}")
    goal = project.vox("model", "choice.ml", "--goal", "covered")
    if goal["proof"] or "proof_covered : Code.Goal_covered" not in goal["template"]:
        raise ValueError("missing hand proof template")
    project.write("choice.antt", goal["template"])
    hole = project.reject("choice", "hole", "V302")
    line, column = hole["span"][0]
    if (hole["path"] != "choice.antt" or "⊢" not in hole["goal"]
            or goal["template"].encode().splitlines()[line - 1][column:] != b"?"):
        raise ValueError(f"expected AnTT's goal at the actual hole, got {hole}")
    project.write("choice.antt", """proof_covered : Code.Goal_covered → Code.Goal_covered
proof_covered assumed = assumed
""")
    weakened = project.reject("choice", "extra-premise", "V301")
    if "Code.Goal_covered" not in weakened.get("error", ""):
        raise ValueError("expected to reject a premise even after successful kernel checks")
    project.write("choice.antt", """axiom forge : Code.Goal_covered
proof_covered : Code.Goal_covered
proof_covered = forge
""")
    axiom = project.reject("choice", "assume", "V301")
    if axiom.get("path") != "choice.antt" or axiom["span"][0] != [1, 6]:
        raise ValueError("expected the position of the axiom")
    project.write("choice.antt", proof)
    advisory = project.vox("diagnose", "--module", "choice.ml")
    note, = advisory["diagnostics"]
    if advisory["proof"] or note["code"] != "V303" or note["severity"] != 3:
        raise ValueError("a supplied proof still needs kernel replay")
    result = project.vox("prove", "choice.ml", "--out", "complete", "-j", project.jobs)
    if (result["kernels"] != ["new", "proved"] or result["axioms"]
            or result["claims"] != ["proof_covered"]
            or result["statements"]["proof_covered"] != '"vox.Code.Goal_covered"'
            or result["written"] != {"proof_covered": goal["goal"]}
            or goal["goal"] not in (project.root / "complete/Code.antt").read_text()
            or result != project.vox("verify", "--module", "choice.ml", "complete")):
        raise ValueError("handwritten proof did not discharge the generated goal")
    project.edits("choice", "complete", ["choice.antt", "complete/Code.antt", "complete/Lib.antt"])
    project.write("choice.ml", (HERE / "choice.ml").read_text().replace("flags 1", "flags 0"))
    project.reject("choice", "different-cell", "V302")
    print("Discharged the original obligation with a handwritten proof.", flush=True)


def failures(project):
    # Deliberately check the natively observed value, even when wrapping
    # is hidden by a later step and the final equality succeeds.
    tests = [
        ("overflow", "i = if i <= max_int then i + 1 else i", "overflow", "low"),
        ("underflow", "i = i - 1", "overflow", "high"),
        ("canceled", "i = i + 1 - 1 = i [@@vox.check]", "overflow", True),
        ("discarded", "i = let _ = i - 1 in false", "overflow", False),
        ("one-past", "a i d = if 0 <= i && i <= Iarray.length a then Iarray.get a i else d",
         "bounds", "Invalid_argument"),
        ("wrong-array", "a b i d = if 0 <= i && i < Iarray.length a then Iarray.get b i else d",
         "bounds", "Invalid_argument"),
        ("bad-cell", "a = if Iarray.length a > 0 then Iarray.get a 0 + 1 else 0",
         "overflow", "low"),
        ("false", "i = (i + 1 [@vox.wrap]) > i [@@vox.check]", "property", False),
    ]
    for name, program, kind, result in tests:
        body = "let f " + program + "\n"
        project.write("bad.ml", body)
        problem = project.reject("bad", name, "V110")
        if problem["fault"]["kind"] != kind or "native" in problem:
            raise ValueError(f"wrong static counterexample for {name}: {problem}")
        test = project.vox("diagnose", "--module", "bad.ml", "--run", "--stdin", status=1, text=body)
        d, = test["diagnostics"]
        data = d["data"]
        if result in ("low", "high"):
            result = data["target"]["minimum" if result == "low" else "maximum"]
        actual = data["native"]
        if (test["proof"] or d["code"] != "V110" or data["observed"] != actual
                or actual not in ({"exception": result}, {"value": result})
                or any(data[k] != problem[k] for k in ("inputs", "fault", "target", "span"))):
            raise ValueError(f"bad replay for {name}: {test}")
        if name == "wrong-array" and [a["length"] for a in data["inputs"][:2]] != [1, 0]:
            raise ValueError("failed to separate the guard and read")
        print(name, "replayed", actual, flush=True)
    project.write("bad.ml", """let f a i =
  if Iarray.length a - 1 = 1 && 0 <= i && i < Iarray.length a then
    not (Iarray.get a 0 && Iarray.get a 1) || Iarray.get a i
  else true
[@@vox.check]
""")
    error = project.reject("bad", "open", "V302")
    if "inputs" in error:
        raise ValueError("an open symbolic goal has no native witness here")
    project.write("bad.ml", "let f a = Array.get a 0\n")
    project.reject("bad", "mutable", "V201")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-bounds-") as tmp:
        project = Project(Path(tmp), sys.argv[1])
        for path in HERE.iterdir():
            if path.suffix in (".ml", ".mli", ".antt"):
                shutil.copyfile(path, project.root / path.name)
        counter(project)
        cursor(project)
        arrays(project)
        choice(project)
        failures(project)
