"""Exercise the ordinary integer helpers and two endpoints of a stream."""
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from parallel.check import compare, prove, run
from pools.check import POOL
from programs.check import Project

SOURCE = (HERE / "signal.ml").read_text()
CLAIMS = ["Code.safe_clip", "Code.safe_change", "Code.safe_before", "Code.safe_after"]


def faults(p):
    def fault(name, code, kind="overflow"):
        p.write("mistake.ml", code)
        return p.replay("mistake", kind, out=name)

    absolute = fault("absolute", "let magnitude n = Int.abs n\n")
    value, = absolute["inputs"]
    if value != absolute["target"]["minimum"] or absolute["native"] != dict(value=value):
        raise ValueError("absolute value can wrap back to the same negative input")
    capped = fault("strict", "let capped n = min 0 (Int.succ n)\n")
    if (capped["inputs"] != [capped["target"]["maximum"]]
            or capped["native"] != dict(value=capped["target"]["minimum"])):
        raise ValueError("the unselected argument is evaluated eagerly")
    local = fault("shadow", "let max x y = x\nlet ok x = max x 0 >= 0 [@@vox.check]\n", "property")
    if int(local["inputs"][0]) >= 0 or local["native"] != dict(value=False):
        raise ValueError("the user owns this function called max")
    for fn, old, new in [("before", "max 0 (Int.pred i)", "Int.pred i"),
                         ("after", "(pred (Iarray.length a))", "(Iarray.length a)")]:
        p.write("signal.ml", SOURCE.replace(old, new))
        example = p.replay("signal", "bounds", out=fn)
        if (example["function"] != fn or example["fault"]["position"] != 0
                or example["inputs"][0]["length"] != 1
                or example["native"] != dict(exception="Invalid_argument")):
            raise ValueError("a single reading must expose the invalid neighbor")
    p.write("signal.ml", SOURCE)


def check(p):
    for name in ("signal.ml", "main.ml", "tests/native.ml"):
        shutil.copyfile(HERE / name, p.root / Path(name).name)
    faults(p)
    prove(p, "signal", CLAIMS, scheduler=POOL)
    p.edits("signal", "signal", ["signal.ml", "signal/Code.antt", "signal/Code/Contract.antt",
                                 "signal/Code/Checked.antt", "signal/signal.cmt", "signal/signal.o"])
    compare(p, "signal", ("signal",))
    run(p, "signal", ("signal",), "main", "0 0 40 140 20 0 200 200\n0 40 140 20 0 200 200 0\n")
    expected = "169 reading pairs and 100 batches passed"
    run(p, "signal", ("signal",), "native", expected + "\n")
    print(expected, "at 1, 2, 4 and 8.", flush=True)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-signal-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
