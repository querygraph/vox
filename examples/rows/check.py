"""The pixel-value contract from Rattle's number_rows, on immutable data."""
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from parallel.check import compare, prove, run
from pools.check import POOL
from programs.check import Project

SOURCE = (HERE / "rows.ml").read_text()
SIGNATURE = (HERE / "rows.mli").read_text()
CLAIMS = ["Code.safe_positive", "Code.safe_numbered", "Code.contract_number_rows",
          "Code.safe_matches", "Code.contract_paint"]


def faults(p):
    p.write("rows.ml", SOURCE.replace("width > 0", "width >= 0"))
    zero = p.replay("rows", "division_by_zero")
    if (zero["inputs"][0] != 0 or zero["firstFailure"] != 0
            or zero["native"] != dict(exception="Division_by_zero")):
        raise ValueError("expected the first worker to divide by zero")
    p.write("rows.ml", SOURCE.replace("fun i -> i / width", "fun i -> (i + 1) / width"))
    shifted = p.replay("rows", "postcondition")
    width, image = shifted["inputs"]
    i = shifted["fault"]["position"]
    if (not 0 <= i < image["length"] or shifted["nativePredicate"] != dict(name="numbered", value=False)
            or shifted["native"]["value"] != i // width + 1):
        raise ValueError("expected a pixel in the following row")
    p.write("rows.ml", SOURCE)
    p.write("rows.mli", SIGNATURE.replace("[@@vox.requires positive]\n  [@@vox.ensures_each matches]",
                                         "[@@vox.ensures_each matches]"))
    bare = p.replay("rows", "division_by_zero", out="missing-precondition")
    if (bare["function"] != "paint" or bare["inputs"][0] != 0 or "settings" not in bare
            or bare["native"] != dict(exception="Division_by_zero")):
        raise ValueError("lost the division in the pooled call")
    p.write("rows.mli", SIGNATURE)


def evidence(p):
    # Submit a guarded worker template just as the reader would.
    # An empty proof must reach AnTT under its own declaration.
    goal = p.vox("model", "rows.ml", "--goal", "paint")
    p.write("rows.antt", goal["template"])
    fault = p.reject("rows", "unfinished", "V302")
    if fault["path"] != "rows.antt" or "proof_paint" not in fault["goal"]:
        raise ValueError("expected the unfilled paint proof")
    (p.root / "rows.antt").unlink()
    result = prove(p, "rows", CLAIMS, scheduler=POOL)
    for fn, test in (("number_rows", "numbered"), ("paint", "matches")):
        goal = result["statements"]["Code.contract_" + fn]
        if (not goal.endswith('("vox.Code.' + test + '" lo₀ hi₀ p₀ p₁ i₀)) "Prim.⊥"))')
                or '"vox.Code.Contract.given" ("vox.Code.positive" lo₀ hi₀ p₀ p₁)' not in goal):
            raise ValueError("the kernel must see the same precondition and pixel predicate")
    p.edits("rows", "rows", ["rows.ml", "rows.mli", "rows/Code.antt", "rows/Code/Quotient.antt",
                              "rows/Code/Contract.antt", "rows/Code/Parallel.antt",
                              "rows/rows.cmt", "rows/rows.o"])


def check(p):
    for name in ("rows.ml", "rows.mli", "main.ml", "tests/native.ml"):
        shutil.copyfile(HERE / name, p.root / Path(name).name)
    faults(p)
    evidence(p)
    compare(p, "rows", ("rows",))
    run(p, "rows", ("rows",), "main", "0 0 0 1 1 1 2 2\n13 13 13 41 41 41 97 97\n")
    expected = "90 numbered images and 450 painted images passed"
    run(p, "rows", ("rows",), "native", expected + "\n")
    print(expected, "at 1, 2, 4 and 8.", flush=True)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-rows-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
