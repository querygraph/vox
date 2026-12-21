"""Check a mutable buffer and an immutable traversal against a common contract."""
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from arithmetic.check import scalar
from programs.check import Project

SOURCE = (HERE / "film.ml").read_text()
CLAIMS = ["Code.safe_calibrated", "Code.safe_correct", "Code.safe_allowed",
          "Code.contract_level", "Code.contract_develop", "Code.contract_direct"]
SUPPORT = ("Machine", "Checked", "Interval", "Direct", "Fill", "Contract", "Digits", "Linear")


def faults(p):
    def replay(text, kind, folder):
        p.write("mistake.ml", text)
        return p.replay("mistake", kind, out=folder)

    early = replay(SOURCE.replace("if raw <= black then 0 else min 255 (raw - black)",
                                  "max 0 (min 255 (raw - black))"), "overflow", "early")
    if (early["inputs"] != [1, early["target"]["minimum"]]
            or early["fault"]["wrapped"] != early["target"]["maximum"]
            or early["native"] != dict(value=255)):
        raise ValueError("subtracting first must turn black to white")

    dim = replay(SOURCE.replace("<- level black raw", "<- min 254 (level black raw)"),
                 "postcondition", "clipped")
    pixel = dict(length=1, default=0, cells=[dict(index=0, value=255)])
    if (dim["inputs"] != [0, pixel] or dim["native"] != dict(value=254)
            or dim["nativePredicate"] != dict(name="correct", value=False)):
        raise ValueError("expected the first white pixel")

    args = ("diagnose", "mistake.ml", "--run", "--max-elements")
    limited = p.vox(*args, "2", status=1)["diagnostics"][0]["data"]
    ready = p.vox(*args, "3", status=1)["diagnostics"][0]["data"]
    if (limited.get("skipped") != dict(elements=3, limit=2) or "native" in limited
            or ready["native"] != dim["native"]):
        raise ValueError("count the input, scratch and result in the replay limit")

    past = replay(SOURCE.replace("pixels i in\n    out", "pixels (i + 1) in\n    out"),
                  "bounds", "past")
    if past["native"] != dict(exception="Invalid_argument") or past["firstFailure"] != 0:
        raise ValueError("missed a bad read at the first write")
    guard = replay(SOURCE.replace("[@@vox.requires calibrated]\n[@@vox.ensures_each correct]", "", 1),
                   "precondition", "calibration")
    if guard["inputs"][0] != 256 or guard["nativePredicate"] != dict(name="allowed", value=False):
        raise ValueError("expected an uncalibrated black level")

    for tag, new in (("wrong-slot", "out.(0) <-"), ("skipped", "if raw > black then out.(i) <-"),
                     ("alias", "let alias = out in alias.(i) <-")):
        p.write("mistake.ml", SOURCE.replace("out.(i) <-", new))
        p.reject("mistake", tag, "V201")


def hand(p):
    p.write("truth.ml", """let all (xs : int iarray) =
  let flags = Array.make (Iarray.length xs) false in
  for i = 0 to Iarray.length xs - 1 do flags.(i) <- true done;
  Iarray.of_array flags
[@@vox.check]
""")
    template = p.vox("model", "truth.ml", "--goal", "all")["template"]
    p.write("truth.antt", template)
    p.reject("truth", "unfinished", "V302")
    p.write("truth.antt", "from std.Path use refl\n\n" + template.replace("?", "refl"))
    scalar(p, "truth", ["proof_all"], ("Machine", "Checked", "Direct", "Interval", "Fill"))


def check(p):
    for name in ("film.ml", "film.mli", "main.ml", "tests/native.ml"):
        shutil.copyfile(HERE / name, p.root / Path(name).name)
    result = scalar(p, "film", CLAIMS, SUPPORT)
    if "parallel" in result or any(name.startswith("aurox") for name in result["native"]):
        raise ValueError("unexpected parallel dependency")
    calls = result["traversals"]["calls"]
    storage = calls["develop"]["storage"]
    if (calls["develop"]["lengthParameter"] != 1 or len(storage["writes"]) != 1
            or "storage" in calls["direct"] or calls["direct"]["operation"] != "Iarray.map"
            or '"vox.Code.Fill.Verified"' not in result["statements"]["Code.contract_develop"]
            or '"vox.Code.Direct.Verified"' not in result["statements"]["Code.contract_direct"]):
        raise ValueError("wrong private storage or contract")
    p.edits("film", "film", ["film.ml", "film/Code/Fill.antt", "film/Code/Interval.antt",
                             "film/Code.antt", "film/film.o", "film/result.json"])
    p.run_plain(p.root / "film", ("film",), [
        ("main", "0 0 0 1 127 255 255\n"), ("native", "526336 checked pixels\n")])
    hand(p)
    faults(p)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-film-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
