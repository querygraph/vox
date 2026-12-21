"""Check the same guard in a scalar function and a scheduled worker."""
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from parallel.check import compare, prove, run
from pools.check import POOL
from programs.check import Project

SOURCE = (HERE / "dial.ml").read_text()
CLAIMS = ["Code.safe_exact", "Code.contract_tick", "Code.safe_inside", "Code.contract_cell",
          "Code.safe_read", "Code.safe_batch", "Code.safe_strict", "Code.safe_sample"]


def faults(p):
    p.write("dial.ml", SOURCE.replace("n < max_int", "n <= max_int", 1))
    body = p.replay("dial", "overflow")
    p.write("dial.ml", SOURCE.replace("n < max_int", "n + 1 > n", 1))
    guard = p.replay("dial", "overflow", out="bad-guard")
    if (body["inputs"] != guard["inputs"]
            or body["native"]["value"] != body["fault"]["wrapped"]
            or guard["native"]["value"] != guard["fault"]["left"]):
        raise ValueError("guard overflow should return the original value")
    p.write("dial.ml", SOURCE.replace("n < max_int -> n + 1", "n < max_int -> n", 1))
    stopped = p.replay("dial", "postcondition")
    if stopped["nativePredicate"] != dict(name="exact", value=False):
        raise ValueError("a stationary tick should violate exact")
    p.write("dial.ml", SOURCE.replace("inside table i ->", "0 <= i && i <= Iarray.length table ->"))
    scalar = p.replay("dial", "precondition")
    p.write("dial.ml", SOURCE.replace("j when inside table j", "j when j >= 0"))
    worker = p.replay("dial", "precondition", out="bad-worker")
    if (scalar["fault"]["arguments"] != worker["fault"]["arguments"]
            or worker["fault"]["position"] != 0
            or any(d["nativePredicate"] != dict(name="inside", value=False)
                   or d["native"] != dict(exception="Invalid_argument") for d in [scalar, worker])):
        raise ValueError("missing checked predicate or array-bound exception")
    p.write("dial.ml", SOURCE)


def evidence(p):
    result = prove(p, "dial", CLAIMS, scheduler=POOL)
    calls = result["parallel"]["calls"]
    if ([bytes(row["message"]) for row in calls["strict"]["failures"]] != [b"missing", b"full"]
            or calls["sample"]["lengthParameter"] != 5
            or [v["name"] for v in calls["sample"]["captures"]] != ["table", "fallback", "keys"]):
        raise ValueError("lost an exception, capture or source of indices")
    code = (p.root / "dial/Code.antt").read_text()
    if code.count("Choice.share") != 2:
        raise ValueError("expected one shared default in read and one in sample")
    p.edits("dial", "dial", ["dial.ml", "dial.mli", "dial/Code.antt",
                               "dial/Code/Choice.antt", "dial/Code/Parallel.antt",
                               "dial/dial.cmt", "dial/dial.o"])


def check(p):
    for name in ("dial.ml", "dial.mli", "main.ml", "tests/native.ml"):
        shutil.copyfile(HERE / name, p.root / Path(name).name)
    faults(p)
    evidence(p)
    compare(p, "dial", ("dial",))
    run(p, "dial", ("dial",), "main", "0 42 true\n42\n-1\n-1\nmissing\n")
    expected = "10 readings, 40 lookups, 60 settings and both failure orders passed"
    run(p, "dial", ("dial",), "native", expected + "\n")
    print(expected, "at 1, 2, 4 and 8.", flush=True)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-meter-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
