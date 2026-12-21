"""Verify new and reused workers, the explicit ownership boundary and exact goals."""
import json
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from programs.check import Project
from parallel.check import compare, prove, run, SCHEDULER

SOURCE = (HERE / "batches.ml").read_text()
SIGNATURE = (HERE / "batches.mli").read_text()
LAW = (HERE / "batches.antt").read_text()
POOL = SCHEDULER + ["Code.Parallel." + name for name in (
    "counted", "can_report", "drained", "main_first", "worker_error", "propagated",
    "pool_code", "all_returned", "reusable", "quiescent", "restart", "pooled_init")]
AUTO = ["Code.safe_bump", "Code.safe_batch", "Code.safe_repeat", "Code.check_correct",
        "Code.check_verify_batch", "Code.safe_require"]
WRITTEN = ["Code.safe_bump", "Code.safe_batch", "Code.check_correct", "Code.safe_require",
           "proof_repeat", "proof_verify_batch"]


def faults(project):
    example = """let add pool xs =
  Aurox.Parallel.init ~pool ~jobs:4 ~grain:8 (Iarray.length xs)
    (fun i -> Iarray.get xs i + 1)
"""
    for label, changed in [
        ("wrong-place", example.replace("add pool xs", "add xs pool")),
        ("capture", example.replace("fun i ->", "fun i -> let _ = pool in")),
        ("indirect", example.replace("~pool ", "~pool:(let p = pool in p) ")),
    ]:
        project.write("bad.ml", changed)
        project.reject("bad", label, "V201")
    project.write("bad.ml", example)
    issue = project.reject("bad", "overflow", "V110")
    response = project.vox("diagnose", "bad.ml", "--run", status=1)
    failure, = response["diagnostics"]
    witness = failure["data"]
    if (failure["code"] != "V110" or issue["span"] != witness["span"]
            or witness["fault"]["position"] != 0 or witness["fault"]["kind"] != "overflow"
            or witness["native"]["value"] != witness["fault"]["wrapped"]):
        raise ValueError("expected native overflow inside a pool")
    print(witness["message"], flush=True)


def proof(project):
    project.write("batches.ml", SOURCE)
    project.write("batches.mli", SIGNATURE)
    first = prove(project, "batches", AUTO, out="auto", scheduler=POOL)
    parallel = first["parallel"]
    if not any("coordinator" in s for s in parallel["assumptions"]):
        raise ValueError("lost the assumption about pool ownership")
    for name, call in parallel["calls"].items():
        reuse = name in ("repeat", "verify_batch", "require")
        if ("pool" in call) != reuse or call["lengthParameter"] != int(reuse):
            raise ValueError("wrong scheduling argument or input ordinal")
        if reuse and (call["pool"]["parameter"] or call["captures"][0]["parameter"] != 1):
            raise ValueError("pool visible to the callback")
    goals = {}
    for fresh, reused in [("batch", "repeat"), ("correct", "verify_batch")]:
        old = project.vox("model", "batches.ml", "--goal", fresh)
        new = project.vox("model", "batches.ml", "--goal", reused)
        if (new["parallel"] != parallel or old["goal"].replace(fresh, reused) != new["goal"]):
            raise ValueError("different logical operation or missing scheduling assumption")
        goals["proof_" + reused] = new["goal"]

    project.write("batches.antt", LAW)
    before, after = SOURCE.split("let repeat pool")
    project.write("batches.ml", before + "let repeat pool" + after.replace(
        "bump (Iarray.get readings i)", "bump (bump (Iarray.get readings i))"))
    if project.reject("batches", "twice", "V302")["path"] != "batches.antt":
        raise ValueError("the old proof must fail on the changed callback")
    project.write("batches.ml", SOURCE)
    result = prove(project, "batches", WRITTEN, scheduler=POOL)
    if result["written"] != goals or any(first["native"][k] != v for k, v in result["native"].items()
                                         if k.endswith((".cmx", ".cmi", ".o"))):
        raise ValueError("handwritten proof changed a goal or the native code")
    project.edits("batches", "batches", ["batches.ml", "batches.mli", "batches.antt",
                  "batches/Code/Parallel.antt", "batches/Code.antt", "batches/Lib.antt",
                  "batches/batches.cmi", "batches/batches.o", "batches/aurox__Parallel.cmi"])
    record = project.root / "batches" / "result.json"
    original = record.read_bytes()
    data = json.loads(original)
    del data["parallel"]["calls"]["repeat"]["pool"]
    record.write_text(json.dumps(data))
    project.vox("verify", "--module", "batches.ml", "batches", status=1)
    record.write_bytes(original)

    cold = project.vox("build", "batches.ml", "-j", project.jobs)
    hot = project.vox("build", "batches.ml", "-j", "1")
    if (cold["reused"] or not hot["reused"] or cold["directory"] != hot["directory"]
            or cold["parallel"] != parallel or hot["parallel"] != parallel):
        raise ValueError("changed scheduler metadata during local reuse")


def check(project):
    for name in ("main.ml", "tests/native.ml"):
        shutil.copyfile(HERE / name, project.root / Path(name).name)
    faults(project)
    proof(project)
    compare(project, "batches", ("batches",))
    run(project, "batches", ("batches",), "main", "41, -, -, 0\n42, -, -, 1\n")
    expected = "56 comparisons, 16 ordered errors and 8 recoveries passed"
    run(project, "batches", ("batches",), "native", expected + "\n")
    print(expected, "at 1, 2, 4 and 8.", flush=True)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-pools-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
