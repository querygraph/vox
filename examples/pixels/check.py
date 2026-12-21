"""Measure constant factors and preserve the original failing operation."""
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from parallel.check import compare, prove, run
from pools.check import POOL
from programs.check import Project
from quotas.check import replay

SOURCE = (HERE / "rgb.ml").read_text()
CLAIMS = ["Code.safe_within", "Code.safe_blue_at", "Code.contract_blue", "Code.safe_channel",
          "Code.check_exact", "Code.safe_gather", "Code.check_audit"]


def faults(p):
    p.write("rgb.ml", SOURCE.replace("3 * pixel + 2", "3 * pixel + 1"))
    wrong = replay(p, "rgb", "postcondition")
    if wrong["nativePredicate"] != dict(name="blue_at", value=False):
        raise ValueError("the offset check should reject a green channel")
    p.write("rgb.ml", SOURCE)
    p.write("bad.ml", """let bad pool ~jobs ~grain pixels =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length pixels)
    (fun i -> 3 * Iarray.get pixels i)
""")
    bad = replay(p, "bad", "overflow")
    fault = bad["fault"]
    if (fault["operator"] != "*" or fault["left"] != 3 or fault["position"] != 0
            or bad["inputs"][0]["length"] != 1 or bad["native"]["value"] != fault["wrapped"]
            or 3 * int(fault["right"]) != int(fault["mathematical"])):
        raise ValueError("expected a one-pixel product overflow")

    p.write("discard.ml", "let f x = 0 * (x + 1)\n")
    problem = p.reject("discard", "ignored", "V110")
    issue, = p.vox("diagnose", "discard.ml", "--run", status=1)["diagnostics"]
    d = issue["data"]
    if (issue["code"] != "V110" or d["inputs"] != problem["inputs"]
            or d["fault"]["operator"] != "+" or d["native"]["value"] != 0):
        raise ValueError("the zero factor hid a failing operand")
    print(d["message"], flush=True)
    p.write("variable.ml", "let square x = x * x\n")
    p.reject("variable", "nonlinear", "V201")


def evidence(p):
    result = prove(p, "rgb", CLAIMS, kind="vox-parallel-1", scheduler=POOL)
    call = result["parallel"]["calls"]["gather"]
    if call["lengthParameter"] != 4 or call["captures"][0]["name"] != "bytes":
        raise ValueError("the indices and data must belong to different arrays")
    p.edits("rgb", "rgb", ["rgb.mli", "rgb.ml", "rgb/Code.antt", "rgb/Code/Linear.antt",
                           "rgb/Code/Product.antt",
                           "rgb/Code/Parallel.antt", "rgb/rgb.cmt", "rgb/rgb.o"])
    report = p.vox("check", "rgb.ml", "-j", p.jobs)
    unit, = report["files"]
    if any(not f["claims"] or f["claims"][0]["origin"] != "generated" for f in unit["functions"]):
        raise ValueError("expected an automatic proof for every function")


def scaled(project):
    # Joining opposite products used to copy a bound 257 times,
    # then expand its partial sums again during cancellation.
    project.write("scales.ml", """let small x = -10 <= x && x <= 10
let pos x = if small x then x * 257 else 0
let neg x = if small x then (-257) * x else 0
let cancel x = not (small x) || pos x + neg x = 0 [@@vox.check]
let stride x = if small x then x * 1024 else 0
""")
    proof = project.vox("prove", "scales.ml", "--out", "scales", "-j", project.jobs)
    if (proof != project.vox("verify", "--module", "scales.ml", "scales")
            or proof["kernels"] != ["new", "proved"] or proof["axioms"]
            or "Code.check_cancel" not in proof["claims"]):
        raise ValueError("did not check cancellation of opposite products")
    code = (project.root / "scales/Code.antt").read_bytes()
    if b"Linear.reduce" not in code or len(code) > 2 * 1024 * 1024:
        raise ValueError("expected a compact binary combination of bounds")


def check(p):
    for name in ("rgb.ml", "rgb.mli", "main.ml", "tests/native.ml"):
        shutil.copyfile(HERE / name, p.root / Path(name).name)
    faults(p)
    scaled(p)
    evidence(p)
    compare(p, "rgb", ("rgb",))
    run(p, "rgb", ("rgb",), "main", "104 80 - - 80\n")
    expected = "65536 pixel offsets, 13 buffer lengths and 78 batch settings passed"
    run(p, "rgb", ("rgb",), "native", expected + "\n")
    print(expected, "at 1, 2, 4 and 8.", flush=True)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-pixels-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
