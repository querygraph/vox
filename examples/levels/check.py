"""Assertions belong to checked execution, including their own evaluation."""
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from parallel.check import compare, prove, run
from pools.check import POOL
from programs.check import Project

SOURCE = (HERE / "levels.ml").read_text()
CLAIMS = ["Code.safe_clip", "Code.safe_normalize", "Code.safe_invert"]


def faults(p):
    def changed(old, new):
        if SOURCE.count(old) != 1:
            raise ValueError(old)
        p.write("levels.ml", SOURCE.replace(old, new))

    changed("100 else n", "101 else n")
    wrong = p.replay("levels", "assertion")
    if (wrong["inputs"][0] <= 100 or wrong["function"] != "clip"
            or wrong["native"] != dict(exception="Assert_failure")):
        raise ValueError("the scalar assertion must fail above 100")
    changed("dark = 100 - light", "dark = 101 - light")
    stuck = p.replay("levels", "assertion", out="worker")
    if (stuck["function"] != "invert" or stuck["fault"]["position"] != 0
            or "settings" not in stuck or stuck["native"] != dict(exception="Assert_failure")):
        raise ValueError("the first pooled worker can return 101")
    rule = "      assert (dark = 100 - light);\n      dark)"
    identity = SOURCE.replace("dark = 100 - light", "dark = light")
    p.write("levels.ml", identity.replace("      dark)", rule))
    complement = p.replay("levels", "assertion", out="complement")
    if (complement["function"] != "invert" or complement["fault"]["position"] != 0
            or complement["native"] != dict(exception="Assert_failure")):
        raise ValueError("the extra test must expose the missing complement")
    changed("else n in", "else assert false in")
    dead = p.replay("levels", "assertion", out="reachable")
    if not 0 <= dead["inputs"][0] <= 100:
        raise ValueError("the middle branch is reachable")
    changed("0 <= x && x <= 100", "n + 1 > n")
    overflow = p.replay("levels", "overflow", out="test")
    if overflow["native"] != dict(exception="Assert_failure"):
        raise ValueError("native addition wrapped while evaluating the assertion")
    p.write("levels.ml", SOURCE)


def same_range(p):
    # A range check cannot distinguish the complement from the original.
    root = p.root / "identity"
    root.mkdir()
    wrong = Project(root, p.jobs)
    wrong.write("levels.ml", SOURCE.replace("dark = 100 - light", "dark = light"))
    shutil.copyfile(HERE / "main.ml", root / "main.ml")
    prove(wrong, "levels", CLAIMS, scheduler=POOL)
    run(wrong, "levels", ("levels",), "main", "0 0 0 20 99 100 100 100\n" * 2)
    print("The identity passes the range assertion but loses the complement.", flush=True)


def evidence(p):
    result = prove(p, "levels", CLAIMS, scheduler=POOL)
    lines = {fn: [a[0][0] for a in spans] for fn, spans in result["assertions"].items()}
    if lines != {"clip": [3], "invert": [15]}:
        raise ValueError("assertion locations must survive offline checking")
    p.edits("levels", "levels", ["levels.ml", "levels/Code.antt", "levels/Code/Contract.antt",
                                  "levels/Code/Checked.antt", "levels/levels.cmt", "levels/levels.o"])


def check(p):
    for name in ("levels.ml", "main.ml", "tests/native.ml"):
        shutil.copyfile(HERE / name, p.root / Path(name).name)
    faults(p)
    same_range(p)
    evidence(p)
    compare(p, "levels", ("levels",))
    run(p, "levels", ("levels",), "main", "0 0 0 20 99 100 100 100\n100 100 100 80 1 0 0 0\n")
    expected = "2001 scalar inputs and 100 batches passed"
    run(p, "levels", ("levels",), "native", expected + "\n")
    print(expected, "at 1, 2, 4 and 8.", flush=True)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-levels-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
