"""One compiler identity, independently checked integer and Boolean uses."""
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from arithmetic.check import scalar
from programs.check import Project

SOURCE = (HERE / "probe.ml").read_text()
CLAIMS = ["Code.safe_inside", "Code.contract_reading", "Code.contract_enabled",
          "Code.safe_some", "Code.safe_none", "Code.safe_correct", "Code.contract_sample"]


def faults(p):
    def replay(old, new, kind, folder):
        p.write("mistake.ml", SOURCE.replace(old, new))
        return p.replay("mistake", kind, out=folder)

    stale = replay("inside flags i && enabled", "inside levels i && enabled",
                   "precondition", "wrong-array")
    if (stale["inputs"] != [dict(length=1, default=0, cells=[]),
                            dict(length=0, default=False, cells=[]), 0]
            or stale["fault"]["function"] != "enabled"
            or stale["nativePredicate"] != dict(name="inside", value=False)
            or stale["native"] != dict(exception="Invalid_argument")):
        raise ValueError("expected a missing Boolean flag")
    flip = replay("enabled flags i then", "not (enabled flags i) then",
                  "postcondition", "inverted")
    if (flip["native"] != dict(value=dict(tag="None"))
            or flip["nativePredicate"] != dict(name="correct", value=False)):
        raise ValueError("expected a disabled reading")
    end = replay("i < Iarray.length xs", "i <= Iarray.length xs", "bounds", "empty")
    if end["inputs"][0]["length"] != 0 or end["native"] != dict(exception="Invalid_argument"):
        raise ValueError("expected an empty array")

    # A real call on flags fails in the compiler. Isolate the two
    # attributes to exercise the contract checker separately.
    narrow = SOURCE.replace("let inside xs", "let inside (xs : int iarray)")
    p.write("mistake.ml", narrow)
    p.reject("mistake", "actual-call", "V202")
    p.write("mistake.ml", narrow.split("let some ")[0])
    bad = p.reject("mistake", "specialized", "V301")
    if "bool iarray" not in bad["message"] or "int iarray" not in bad["message"]:
        raise ValueError("show both types")
    p.write("mistake.ml", SOURCE.replace("Some (reading levels i)", "Some (Iarray.get levels i)"))
    p.reject("mistake", "too-general", "V301")
    p.write("probe.mli", (HERE / "probe.mli").read_text().replace("'a iarray", "int iarray"))
    p.reject("probe", "narrowed", "V201")


def check(p):
    for name in ("probe.ml", "probe.mli", "main.ml", "tests/native.ml"):
        shutil.copyfile(HERE / name, p.root / Path(name).name)
    result = scalar(p, "probe", CLAIMS, ("Machine", "Contract", "Choice"))
    guards = result["contracts"]
    uid = guards["reading"]["requires"]["uid"]
    for name, ty, printed in [("reading", "int", "std.Int.ℤ"), ("enabled", "bool", "std.Bool.Bool")]:
        guard = guards[name]["requires"]
        claim = result["statements"]["Code.contract_" + name]
        if (guard["uid"] != uid or guard["name"] != "inside" or guard["types"] != [["data", ty]]
                or f'"vox.Code.inside" "{printed}"' not in claim):
            raise ValueError("wrong instance")
    p.edits("probe", "probe", ["probe.ml", "probe.mli", "probe/Code.antt",
                              "probe/probe.o", "probe/result.json"])
    p.run_plain(p.root / "probe", ("probe",), [
        ("main", "level 0\nlevel 18\nunavailable\nunavailable\n"),
        ("native", "39858 checked probes\n")])
    faults(p)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-probes-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
