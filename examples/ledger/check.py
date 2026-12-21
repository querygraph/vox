"""Exercise an immutable fold, including establishment, preservation and return."""
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from arithmetic.check import scalar
from programs.check import Project

SOURCE = (HERE / "ledger.ml").read_text()
CLAIMS = ["Code.safe_counted", "Code.safe_within", "Code.contract_count",
          "Code.safe_credit", "Code.safe_valid", "Code.safe_retained", "Code.safe_covered",
          "Code.contract_total"]


def faults(p):
    def run(source, kind, folder):
        p.write("mistake.ml", source + "\n")
        return p.replay("mistake", kind, out=folder)

    early = run(SOURCE.replace(") 0 xs", ") 1 xs"), "invariant", "initial")
    if early["inputs"][0]["length"] != 0 or early["fault"]["visited"] != 0:
        raise ValueError("expected a failed invariant on empty input")
    step = run(SOURCE.replace("n + 1", "n + 2"), "invariant", "step")
    if (step["fault"]["visited"] != 1 or step["native"] != dict(value=2)
            or step["nativePredicate"] != dict(name="counted", value=False)):
        raise ValueError("expected an incorrect increment at the first deposit")
    end = run(SOURCE.replace("n <= Iarray.length", "n < Iarray.length"), "postcondition", "empty")
    if end["nativePredicate"] != dict(name="within", value=False):
        raise ValueError("expected an incorrect strict bound")
    total = run("let sum xs = Iarray.fold_left ( + ) 0 xs", "overflow", "second")
    if (total["fault"]["step"] != 1 or total["inputs"][0]["length"] != 2
            or total["fault"]["wrapped"] != total["native"]["value"]):
        raise ValueError("expected a real overflow in the second addition")
    missed = run("let f xs = Iarray.fold_left (fun n x -> let _ = n + x in x) 0 xs",
                 "overflow", "discard")
    if missed["fault"]["step"] != 1 or missed["native"]["value"] == missed["fault"]["wrapped"]:
        raise ValueError("discarded an unchecked sum")

    p.write("mistake.ml", SOURCE.replace(" && total <= seen", "").replace("(seen : int)", "(_ : int)"))
    weak = p.reject("mistake", "weak", "V302")
    if "inputs" in weak or "induction step" not in weak["message"]:
        raise ValueError("an abstract accumulator cannot serve as an example")


def handwritten(p):
    p.write("stay.ml", """let stay (initial : int) (xs : int iarray) =
  Iarray.fold_left (fun x _ -> x) initial xs
""")
    goal = p.vox("model", "stay.ml", "--goal", "stay")
    text = goal["template"]
    if text.count("?") != 3 or "Fold.Checks" not in goal["goal"]:
        raise ValueError("expected initialization, step and finish")
    p.write("stay.antt", text)
    p.reject("stay", "incomplete", "V302")
    for part in ("((h₈, h₉), refl)", "(live, λ _. (bounds, refl))", "bounds"):
        text = text.replace("?", part, 1)
    p.write("stay.antt", "from std.Path use refl\n\n" + text)
    scalar(p, "stay", ["proof_stay"], ("Machine", "Checked", "Fold"))
    p.write("stay.ml", (p.root / "stay.ml").read_text().replace("x _ -> x", "x _ -> x + 1"))
    p.reject("stay", "stale", "V302")


def check(p):
    for name in ("ledger.ml", "ledger.mli", "main.ml", "tests/native.ml"):
        shutil.copyfile(HERE / name, p.root / Path(name).name)
    result = scalar(p, "ledger", CLAIMS, ("Machine", "Checked", "Fold", "Contract", "Digits", "Linear"))
    if "parallel" in result or any(name.startswith("aurox") for name in result["native"]):
        raise ValueError("the standard fold is independent of Aurox")
    for name, pos in (("count", 0), ("total", 1)):
        call = result["folds"]["calls"][name]
        claim = result["statements"]["Code.contract_" + name]
        if (call["operation"] != "Iarray.fold_left" or call["lengthParameter"] != pos
                or '"vox.Code.Fold.Verified"' not in claim or f'"vox.Code.{name}"' not in claim):
            raise ValueError("wrong accumulation claim for " + name)
        goal = p.vox("model", "ledger.ml", "--goal", name)
        if goal["folds"] != result["folds"]:
            raise ValueError("missing loop assumptions")
    p.edits("ledger", "ledger", ["ledger.mli", "ledger/Code.antt", "ledger/Code/Fold.antt",
                                 "ledger/ledger.cmt"])
    p.run_plain(p.root / "ledger", ("ledger",), [
        ("main", "3 accepted, balance 59\nstops at max_int = true\n"),
        ("native", "4682 counts and 23410 balances passed\n")])
    faults(p)
    handwritten(p)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-ledger-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
