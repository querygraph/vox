"""Use one immutable band from each worker and trace a broken comparison."""
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from parallel.check import compare, prove, run
from pools.check import POOL
from programs.check import Project

SOURCE = (HERE / "band.ml").read_text()
CLAIMS = ["Code.safe_allowed", "Code.safe_advanced", "Code.contract_next",
          "Code.check_exact", "Code.safe_batch", "Code.check_audit", "law_next"]


def faults(p):
    p.write("band.ml", SOURCE.replace("r.active && ", ""))
    problem = p.reject("band", "inactive", "V302")
    if problem["path"] != "band.antt":
        raise ValueError("expected the law to catch the missing flag")
    p.write("band.ml", SOURCE)
    p.write("wrong.ml", SOURCE.splitlines()[0] + """
let bad pool ~jobs ~grain r xs =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length xs)
    (fun i ->
      let n = Iarray.get xs i in
      if r.active && r.start <= n && n <= r.stop then n + 1 else n)
""")
    failure = p.reject("wrong", "overflow", "V110")
    issue, = p.vox("diagnose", "wrong.ml", "--run", status=1)["diagnostics"]
    d = issue["data"]
    record, array = d["inputs"]
    if (issue["code"] != "V110" or d["inputs"] != failure["inputs"]
            or not record["fields"]["active"] or record["fields"]["stop"] != d["fault"]["left"]
            or d["fault"]["position"] >= array["length"] or d["native"]["value"] != d["fault"]["wrapped"]):
        raise ValueError("missing native overflow on a captured record")
    print(d["message"], flush=True)


def evidence(p):
    result = prove(p, "band", CLAIMS, kind="vox-mixed-1", scheduler=POOL)
    for name in ("batch", "audit"):
        call = result["parallel"]["calls"][name]
        if (call["lengthParameter"] != 4 or call["captures"][0] !=
                dict(name="r", parameter=3, type=["data", "band"])):
            raise ValueError("record not linked to its native position")
    p.edits("band", "band", ["band.antt", "band.mli", "band/Code.antt", "band/Code/Parallel.antt",
                             "band/band.cmt", "band/band.o"])
    report = p.vox("check", "band.ml", "-j", p.jobs)
    unit, = report["files"]
    row = next(x for x in unit["functions"] if x["name"] == "next")
    if [item["kind"] for item in row["claims"]] != ["contract", "law"]:
        raise ValueError("the postcondition and the author's law must both hold")


def check(p):
    for name in ("band.ml", "band.mli", "band.antt", "main.ml", "tests/native.ml"):
        shutil.copyfile(HERE / name, p.root / Path(name).name)
    faults(p)
    evidence(p)
    compare(p, "band", ("band",))
    run(p, "band", ("band",), "main", "7 9 10 11 11\n")
    expected = "162 bands, 1458 scalar inputs, 810 batch settings passed"
    run(p, "band", ("band",), "native", expected + "\n")
    print(expected, "at 1, 2, 4 and 8.", flush=True)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-bands-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
