"""Check the order in which data and scheduling parameters are validated."""
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from parallel.check import compare, prove, run
from pools.check import POOL
from programs.check import Project

SOURCE = (HERE / "tickets.ml").read_text()
CLAIMS = ["Code.safe_valid", "Code.safe_advances", "Code.contract_step", "Code.entry_direct",
          "Code.contract_once", "Code.entry_fresh", "Code.contract_batch", "Code.entry_next"]


def faults(p):
    for name, old, new, code in (
            ("swapped", "workers ~jobs ~grain ids)", "workers ~jobs:grain ~grain:jobs ids)", "V201"),
            ("changed", "workers ~jobs ~grain ids)", "workers ~jobs:(jobs+1) ~grain ids)", "V201"),
            ("weak", "x < max_int", "x <= max_int", "V110"),
            ("wrong", "Iarray.get ids i + 1", "Iarray.get ids i", "V110")):
        p.write("bad.ml", SOURCE.replace(old, new))
        p.reject("bad", name, code)


def check(p):
    for name in ("tickets.ml", "tickets.mli", "main.ml", "tests/native.ml"):
        shutil.copyfile(HERE / name, p.root / Path(name).name)
    result = prove(p, "tickets", CLAIMS, scheduler=POOL)
    entry = result["entryPoints"]
    for fn, work, parameter in (("fresh", "once", 0), ("next", "batch", 1)):
        route = entry[fn]
        stmt = result["statements"]["Code.entry_" + fn]
        if (route["worker"]["name"] != work or route["validator"]["name"] != "valid"
                or route["jobs"]["parameter"] != parameter
                or '"vox.Code.Parallel.Configured"' not in stmt or '"vox.Code.advances"' not in stmt):
            raise ValueError("lost a worker, validator, setting or predicate")
    if (entry["next"]["arguments"] != [3] or entry["next"]["grain"]["parameter"] != 2
            or entry["next"]["pool"]["name"] != "workers" or "grain" in entry["fresh"]
            or entry["fresh"]["arguments"] != [1] or "jobs" in entry["direct"]):
        raise ValueError("incorrect argument binding")
    p.edits("tickets", "tickets", ["tickets.ml", "tickets.mli", "tickets/Code/Entry.antt",
                                    "tickets/Code/Parallel.antt", "tickets/tickets.o", "tickets/result.json"])
    compare(p, "tickets", ("tickets",))
    run(p, "tickets", ("tickets",), "main",
        "rejected data\ninvalid parallelism\ninvalid parallel range\naccepted 1 10\n")
    run(p, "tickets", ("tickets",), "native", "1247 calls checked\n")
    print("1,247 calls checked at 1, 2, 4 and 8.", flush=True)
    faults(p)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-tickets-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
