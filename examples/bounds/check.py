"""Install and run the cursor. The driver itself has no AnTT dependencies."""
import json
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from programs.check import Project

SAFE = ["advance", "retreat", "next", "cycle", "previous"]
CLAIMS = {"Code.safe_" + n for n in SAFE} | {
    "Code.check_forward", "Code.check_reversible", "law_advance"}


def cursor(project):
    for path in HERE.iterdir():
        if path.suffix in (".ml", ".mli", ".antt"):
            shutil.copyfile(path, project.root / path.name)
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
        cursor(project)
        arrays(project)
        failures(project)
