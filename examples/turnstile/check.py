"""Compare the loop and fold. Break an update that preserves the net bound."""
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from arithmetic.check import scalar
from programs.check import Project

SOURCE = (HERE / "gate.ml").read_text()
COUNTER = SOURCE.split("\nlet accumulate ")[0]
CLAIMS = ["Code.safe_valid", "Code.safe_bounded", "Code.safe_progress", "Code.safe_within",
          "Code.safe_moved", "Code.contract_count", "Code.contract_accumulate"]
SUPPORT = ("Machine", "Checked", "Fold", "Interval", "Iteration", "Contract", "Digits", "Linear")


def faults(p):
    def replay(text, kind, folder):
        p.write("mistake.ml", text + "\n")
        return p.replay("mistake", kind, out=folder)

    wrong = COUNTER.replace("if !people < capacity then incr people", """if i > 0 && !people = initial && !people <= capacity - 2 then
        people := !people + 2
      else if !people < capacity then incr people""")
    p.write("weak.ml", wrong.replace("[@@vox.step moved]\n", ""))
    weak = scalar(p, "weak", CLAIMS[:-1], SUPPORT)
    if '"vox.Code.Iteration.Verified"' not in weak["statements"][CLAIMS[-2]]:
        raise ValueError("expected the ordinary invariant to hold")
    fault = replay(wrong, "transition", "double")
    events = dict(length=2, default=False, cells=[dict(index=1, value=True)])
    if (fault["inputs"] != [2, 0, events] or fault["native"] != dict(value=2)
            or fault["fault"]["step"] != 1 or fault["fault"]["before"] != 0
            or fault["fault"]["after"] != 2 or fault["nativePredicate"] != dict(name="moved", value=False)):
        raise ValueError("expected a doubled admission at the second event")
    missed = replay(SOURCE.replace("then n else n + 1", "then n else n"),
                    "transition", "ignored")
    if missed["function"] != "accumulate" or missed["native"] != dict(value=0):
        raise ValueError("expected an ignored admission in the fold")
    bad = replay(COUNTER.replace("!people < capacity", "!people <= capacity"), "overflow", "full")
    if bad["fault"]["step"] != 0 or bad["native"]["value"] != bad["target"]["minimum"]:
        raise ValueError("missed a full counter wrapping below zero")
    low = replay("""let f (xs : int iarray) =
  let n = ref min_int in
  for i = 0 to Iarray.length xs - 1 do decr n done;
  !n""", "overflow", "empty")
    if low["fault"]["step"] != 0 or low["native"]["value"] != low["target"]["maximum"]:
        raise ValueError("missed a decrement wrapping up to the maximum")
    past = replay(COUNTER.replace("Iarray.get events i then (", "Iarray.get events (i + 1) then ("),
                  "bounds", "past")
    if past["fault"]["step"] != 0 or past["native"] != dict(exception="Invalid_argument"):
        raise ValueError("missed an out-of-bounds read")

    p.write("gate.mli", (HERE / "gate.mli").read_text().replace("[@@vox.step moved]", "", 1))
    p.reject("gate", "missing-step", "V301")


def check(p):
    for name in ("gate.ml", "gate.mli", "main.ml", "tests/native.ml"):
        shutil.copyfile(HERE / name, p.root / Path(name).name)
    result = scalar(p, "gate", CLAIMS, SUPPORT)
    if "parallel" in result or any(name.startswith("aurox") for name in result["native"]):
        raise ValueError("a private loop must work without Aurox")
    calls = result["folds"]["calls"]
    for name, operation in (("count", "for"), ("accumulate", "Iarray.fold_left")):
        call = calls[name]
        claim = result["statements"]["Code.contract_" + name]
        if (call["operation"] != operation or call["lengthParameter"] != 2
                or '"vox.Code.Iteration.WithSteps"' not in claim or '"vox.Code.moved"' not in claim):
            raise ValueError("expected a rule about successive values")
    if len(calls["count"]["cell"]["writes"]) != 2 or "cell" in calls["accumulate"]:
        raise ValueError("unexpected mutation")
    p.edits("gate", "gate", ["gate.mli", "gate/gate.cmt", "gate/Code.antt", "gate/Code/Fold.antt",
                             "gate/Code/Interval.antt", "gate/Code/Iteration.antt"])
    p.run_plain(p.root / "gate", ("gate",), [
        ("main", "loop 1, fold 1\nloop 0, fold 0\nloop 1, fold 1\n"),
        ("native", "24553 pairs of occupancy counts passed\n")])
    faults(p)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-turnstile-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
