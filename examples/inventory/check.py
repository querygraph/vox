"""Check two reads of immutable records and one returned bin per worker."""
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

SOURCE = (HERE / "bins.ml").read_text()
CLAIMS = ["Code.safe_available", "Code.safe_picked", "Code.contract_pick",
          "Code.check_agrees", "Code.safe_batch", "Code.check_audit", "law_pick"]


def faults(p):
    p.write("bins.ml", SOURCE.replace("not b.locked && ", ""))
    if p.reject("bins", "unlocked", "V302")["path"] != "bins.antt":
        raise ValueError("missed the locked bin")
    p.write("bins.ml", SOURCE)
    p.write("wrong.ml", SOURCE.splitlines()[0] + """
let bad pool ~jobs ~grain bins =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length bins)
    (fun i ->
      let b = Iarray.get bins i in
      if not b.locked && b.floor <= b.count then { b with count = b.count - 1 } else b)
""")
    extra = replay(p, "wrong", "overflow")
    array, = extra["inputs"]
    cell, = array["cells"]
    before = cell["value"]["fields"]
    after = extra["native"]["value"]["fields"]
    if (array["length"] != 1 or extra["fault"]["position"] != 0 or before["locked"]
            or before["count"] != before["floor"] or before["count"] != extra["fault"]["left"]
            or after != dict(before, count=extra["fault"]["wrapped"])):
        raise ValueError("expected a native underflow in a single bin")

    p.write("crossed.ml", SOURCE.splitlines()[0] + """
let bad bins i j =
  if 0 <= i && i < Iarray.length bins && 0 <= j && j < Iarray.length bins then
    let x = Iarray.get bins i in
    let y = Iarray.get bins j in
    x.locked = y.locked
  else true
[@@vox.check]
""")
    bad = replay(p, "crossed", "property")
    array, i, j = bad["inputs"]
    if (array["length"] != 2 or i == j or bad["native"]["value"] is not False
            or len(array["cells"]) != 1 or not array["cells"][0]["value"]["fields"]["locked"]):
        raise ValueError("expected two distinct bins")


def evidence(p):
    result = prove(p, "bins", CLAIMS, kind="vox-mixed-1", scheduler=POOL)
    code = (p.root / "bins/Code.antt").read_text()
    if ("fits₀bin" not in code or "Machine.sameCell" not in code or
            any("ap₀ field" + i + "bin" not in code for i in "₀₁₂")):
        raise ValueError("incomplete proof about projections")
    for name in ("batch", "audit"):
        if result["parallel"]["calls"][name]["lengthParameter"] != 3:
            raise ValueError("wrong position for record array")
    p.edits("bins", "bins", ["bins.ml", "bins.mli", "bins.antt", "bins/Code.antt",
                             "bins/Code/Machine.antt", "bins/bins.cmt", "bins/bins.o"])
    report = p.vox("check", "bins.ml", "-j", p.jobs)
    unit, = report["files"]
    row = next(x for x in unit["functions"] if x["name"] == "pick")
    if [item["kind"] for item in row["claims"]] != ["contract", "law"]:
        raise ValueError("missing postcondition or law for pick")


def check(p):
    for name in ("bins.ml", "bins.mli", "bins.antt", "main.ml", "tests/native.ml", "tests/widths.ml"):
        shutil.copyfile(HERE / name, p.root / Path(name).name)
    faults(p)
    widths = p.vox("check", "widths.ml", "-j", p.jobs)["evidence"]
    if (widths["claims"] != ["Code.safe_first", "Code.check_different",
                             "Code.check_consistent", "Code.safe_next"]
            or widths["kernels"] != ["new", "proved"] or widths["axioms"]):
        raise ValueError("missing record width checks")
    evidence(p)
    compare(p, "bins", ("bins",))
    run(p, "bins", ("bins",), "main", "3 -> 2\n3 -> 3\n1 -> 1\n")
    expected = "162 bins, 26896 pairs of indices and 42 batch settings passed"
    run(p, "bins", ("bins",), "native", expected + "\n")
    print(expected, "at 1, 2, 4 and 8.", flush=True)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-inventory-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
