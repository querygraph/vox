"""Prove a signed record law and check both native units in an installed client."""
import operator
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from parallel.check import compare, run
from pools.check import POOL
from programs.check import Project

USING = ("--using", "gauge.ml")
BASE = ["Code.check_clean", "law_clamp"]
EXPECTED = ["Provider." + name for name in BASE] + ["Code.safe_batch", "Code.check_audit", *POOL]


def comparisons(p):
    # Reference answers for twelve ordered pairs, including reversed negatives.
    ops = [("=", operator.eq), ("<>", operator.ne), ("<", operator.lt),
           (">", operator.gt), ("<=", operator.le), (">=", operator.ge)]
    pairs = [(-5, -2), (-2, -5), (-2, -2), (-1, 0), (0, -1), (1, -1),
             (0, 0), (0, 3), (3, 0), (2, 5), (5, 2), (5, 5)]
    source = ["type point = { x : int; y : int }"]
    for i, (op, test) in enumerate(ops):
        source.append(f"let order{i} p = p.x {op} p.y")
        terms = []
        for a, b in pairs:
            guard = "" if test(a, b) else "not "
            terms.append(f"{guard}(order{i} {{ x = ({a}); y = ({b}) }})")
        source.append(f"let good{i} (_ : point) = " + " && ".join(terms) + " [@@vox.check]")
    p.write("compare.ml", "\n".join(source) + "\n")
    p.prove("compare", "comparisons", [f"Code.check_good{i}" for i in range(6)])


def failures(p):
    text = (HERE / "gauge.ml").read_text()
    observed = p.vox("diagnose", "gauge.ml", "--stdin", "--run",
                     text=text.replace("level < 0", "level > 0"), status=1)
    issue, = observed["diagnostics"]
    if (issue["code"] != "V110" or issue["data"]["function"] != "clean"
            or issue["data"]["native"] != dict(value=False)):
        raise ValueError("missing negative level")
    print(issue["data"]["message"], flush=True)
    p.reject("gauge", "small", "V402", "--cases", "8")
    p.write("gauge.ml", text.replace("let clamp x =", "let clamp x = let _ = x.level + 1 in"))
    p.reject("gauge", "discard", "V201")
    for name, change in [("reset", "{ station = 0; level = 0 }"), ("zero", "{ x with level = 0 }")]:
        p.write("gauge.ml", text.replace("else x", "else " + change))
        problem = p.reject("gauge", name, "V302")
        if problem["path"] != "gauge.antt":
            raise ValueError("the nonnegative property should still hold")
    p.write("gauge.ml", text)


def check(p):
    for name in ("gauge.ml", "gauge.mli", "gauge.antt", "survey.ml", "survey.mli", "main.ml", "tests/native.ml"):
        shutil.copyfile(HERE / name, p.root / Path(name).name)
    comparisons(p)
    failures(p)
    p.prove("gauge", "gauge", BASE)
    result = p.vox("prove", "survey.ml", *USING, "-j", p.jobs, "--out", "survey")
    if (result["claims"] != EXPECTED or result["axioms"] or result["kernels"] != ["new", "proved"]
            or result != p.vox("verify", "--module", "survey.ml", *USING, "survey")
            or result["dependency"]["families"]["reading"] != "Gauge.reading"
            or result["parallel"]["calls"]["batch"]["mapping"]["name"] != "clamp"):
        raise ValueError("missing cell rule or unchecked library")
    p.edits("survey", "survey", ["gauge.ml", "gauge.antt", "survey/Provider/Code.antt",
                                "survey/Code.antt", "survey/survey.o", "survey/gauge.o"], *USING)
    units = ("gauge", "survey")
    compare(p, "survey", units)
    run(p, "survey", units, "main", "9 0\n7 25\n")
    expected = "108525 readings passed"
    run(p, "survey", units, "native", expected + "\n")
    print(expected, "at 1, 2, 4 and 8.", flush=True)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-readings-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
