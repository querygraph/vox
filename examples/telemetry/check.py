"""Run two public callers, including every checked schedule and native branch."""
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from parallel.check import compare, prove, run
from pools.check import POOL
from programs.check import Project

SOURCE = (HERE / "telemetry.ml").read_text()
CLAIMS = ["Code.safe_complete", "Code.safe_same", "Code.contract_unpack", "Code.entry_direct",
          "Code.contract_gather", "Code.entry_collect"]


def faults(p):
    for name, old, new, code in (
            ("unprotected", "if complete xs then Some (gather xs) else None", "Some (gather xs)", "V201"),
            ("wrong", "Option.get (Iarray.get xs i)", "0", "V110"),
            ("weak", "Option.is_some reading", "Option.is_none reading", "V110"),
            ("raises", "Option.get (Iarray.get xs i)", 'if i = 0 then invalid_arg "missing" else i', "V110")):
        p.write("bad.ml", SOURCE.replace(old, new))
        p.reject("bad", name, code)


def check(p):
    for name in ("telemetry.ml", "telemetry.mli", "main.ml", "tests/native.ml"):
        shutil.copyfile(HERE / name, p.root / Path(name).name)
    result = prove(p, "telemetry", CLAIMS)
    gather = result["parallel"]["calls"]["gather"]
    if (gather["jobs"], gather["grain"], gather["lengthParameter"]) != (8, 256, 0):
        raise ValueError("lost the initializer settings")
    for name, worker, theorem in (("direct", "unpack", "Entry.Verified"),
                                   ("collect", "gather", "Parallel.Admitted")):
        statement = result["statements"]["Code.entry_" + name]
        route = result["entryPoints"][name]
        if ('"vox.Code.' + theorem + '"' not in statement or '"vox.Code.same"' not in statement
                or route["worker"]["claim"] != "Code.contract_" + worker
                or route["validator"]["name"] != "complete" or route["arguments"] != [0]):
            raise ValueError("an incomplete decision reached the interface")
    p.edits("telemetry", "telemetry", ["telemetry.ml", "telemetry.mli", "telemetry/Code/Entry.antt",
                                       "telemetry/Code/Parallel.antt", "telemetry/telemetry.o",
                                       "telemetry/result.json"])
    compare(p, "telemetry", ("telemetry",))
    run(p, "telemetry", ("telemetry",), "main", "3 readings 4 0 -3\nincomplete\n0 readings\n")
    run(p, "telemetry", ("telemetry",), "native", "68 batches checked twice\n")
    print("68 batches passed both ways at 1, 2, 4 and 8.", flush=True)
    # A second initializer with run-time labels brings its own
    # decision type. Check the two definitions together in AnTT.
    p.write("mixed.ml", SOURCE + """
let other pool ~jobs ~grain (ys : int iarray) =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length ys) (fun i -> Iarray.get ys i)
""")
    prove(p, "mixed", [*CLAIMS, "Code.safe_other"], scheduler=POOL)
    faults(p)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-telemetry-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
