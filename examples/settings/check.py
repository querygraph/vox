"""Check the two labelled scheduler slots, signed inputs and a live native replay."""
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from programs.check import Project
from parallel.check import compare, prove, run
from pools.check import POOL

CODE = (HERE / "decoder.ml").read_text()
CLAIMS = ["Code.safe_decode_batch", "Code.check_audit", "Code.check_lossless"]


def faults(project):
    for name, changed in [
        ("swapped", CODE.replace("init ~jobs ~grain", "init ~jobs:grain ~grain:jobs")),
        ("mixed", CODE.replace("init ~jobs ~grain", "init ~jobs:8 ~grain")),
        ("borrowed", CODE.replace("~pool ~jobs ~grain", "~pool ~jobs ~grain:jobs")),
        ("capture", CODE.replace("fun i -> decode", "fun i -> let _ = grain in decode")),
    ]:
        project.write("decoder.ml", changed)
        project.reject("decoder", name, "V201")
    project.write("decoder.ml", CODE)
    project.write("bad.ml", """let bad pool ~jobs ~grain xs =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length xs)
    (fun i -> Iarray.get xs i + 1)
""")
    fault = project.reject("bad", "overflow", "V110")
    failure, = project.vox("diagnose", "bad.ml", "--run", status=1)["diagnostics"]
    witness = failure["data"]
    if (witness["inputs"] != fault["inputs"] or witness["settings"] != dict(jobs=2, grain=1)
            or witness["native"]["value"] != fault["fault"]["wrapped"]):
        raise ValueError("failed replay with explicit settings")
    print(witness["message"], flush=True)


def evidence(project):
    result = prove(project, "decoder", CLAIMS, kind="vox-mixed-1", scheduler=POOL)
    for name, claim, offset in [("decode_batch", CLAIMS[0], 0), ("audit", CLAIMS[1], 1)]:
        site = result["parallel"]["calls"][name]
        if (site["jobs"]["parameter"] != offset or site["grain"]["parameter"] != offset + 1
                or site["lengthParameter"] != offset + 2 or site["captures"][0]["parameter"] != offset + 2
                or '"vox.Code.Parallel.AllSettings"' not in result["statements"][claim]):
            raise ValueError("wrong settings or incomplete schedule statement")
        goal = project.vox("model", "decoder.ml", "--goal", name, "--cases", "0")
        if "Parallel.Worker" not in goal["goal"] or "Parallel.everySetting" not in goal["goal"]:
            raise ValueError("missing proof for an arbitrary pair of settings")
    project.edits("decoder", "decoder", ["decoder.ml", "decoder.mli", "decoder/Code/Parallel.antt",
                  "decoder/Code.antt", "decoder/aurox__Parallel.o", "decoder/decoder.cmx"])
    cold = project.vox("build", "decoder.ml", "-j", project.jobs)
    hot = project.vox("build", "decoder.ml", "-j", "1")
    if cold["reused"] or not hot["reused"] or hot["parallel"] != result["parallel"]:
        raise ValueError("settings missing on reuse")


def check(project):
    for name in ("decoder.ml", "decoder.mli", "main.ml", "tests/native.ml"):
        shutil.copyfile(HERE / name, project.root / Path(name).name)
    faults(project)
    evidence(project)
    compare(project, "decoder", ("decoder",))
    run(project, "decoder", ("decoder",), "main", "1 - 0 ?\n")
    expected = "270 admissible and 378 rejected configurations, fresh and pooled"
    run(project, "decoder", ("decoder",), "native", expected + "\n")
    print(expected, "at 1, 2, 4 and 8.", flush=True)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-settings-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
