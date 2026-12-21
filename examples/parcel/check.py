"""Keep the selected binder, the full address and the first matching alternative."""
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from programs.check import Project

TEXT = (HERE / "parcel.ml").read_text()
SPEC = (HERE / "parcel.mli").read_text()
PROOF = (HERE / "parcel.antt").read_text()


def generated(project):
    project.write("parcel.ml", TEXT)
    project.write("parcel.mli", SPEC.replace(" [@@vox.law]", ""))
    example = project.vox("model", "parcel.ml", "--cases", "11")
    code = example["code"]
    if (code.count(" = Prim.simp ") != 5 or code.count(" = refl") != 6
            or code.count("(cond ") != 1):
        raise ValueError("expected five stamp cases and one induction step per parcel")
    project.reject("parcel", "budget", "V402", "--cases", "10")
    project.write("parcel.ml", TEXT.replace("-> West (true, x)", "-> West (false, x)"))
    project.reject("parcel", "unstamped", "V302")
    case, = project.vox("diagnose", "parcel.ml", "--run", status=1)["diagnostics"]
    if (case["code"] != "V110" or case["data"]["native"] != {"value": False}
            or "Parcel.West" not in case["data"]["call"]):
        raise ValueError(f"wrong unstamped example {case}")
    print("Witness", case["data"]["call"], flush=True)


def law(project):
    project.write("parcel.mli", SPEC)
    project.write("parcel.antt", PROOF)
    for reason, source in [
        ("discard", TEXT.replace("-> West (true, x)", "-> Empty")),
        ("priority", TEXT.replace("Some x, _ | _, Some x", "_, Some x | Some x, _")),
    ]:
        project.write("parcel.ml", source)
        issue = project.reject("parcel", reason, "V302")
        if issue["path"] != "parcel.antt":
            raise ValueError("the generated requirements should still hold")
    project.write("parcel.ml", TEXT)
    project.prove("parcel", "sent", ["Code.check_ready", "Code.check_sent",
                                     "law_address", "law_pick", "law_priority"])
    project.tamper("parcel", "sent")
    first = project.vox("build", "parcel.ml", "-j", project.jobs)
    again = project.vox("build", "parcel.ml", "-j", project.jobs)
    if first["reused"] or not again["reused"]:
        raise ValueError("expected only the second build to reuse a proof")
    project.run_plain(Path(first["directory"]), ["parcel"], [
        ("main", "Ada, Grace, return\nDeliver first to Ada\n"),
        ("native", "66430 batches, both defaults and all nine priorities passed\n"),
    ])


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-parcel-") as tmp:
        client = Project(Path(tmp), sys.argv[1])
        for name in ("main.ml", "tests/native.ml"):
            shutil.copyfile(HERE / name, client.root / Path(name).name)
        generated(client)
        law(client)
