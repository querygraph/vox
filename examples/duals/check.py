"""Use a single-plan proof to check a batch, including a manual replacement."""
import json
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from programs.check import Project
from parallel.check import compare, prove, run
from pools.check import POOL

SOURCE = (HERE / "duals.ml").read_text()
SIGNATURE = (HERE / "duals.mli").read_text()
LAW = (HERE / "duals.antt").read_text()
HAND = LAW + """
proof_compatible : Code.Goal_compatible
proof_compatible A (Send x) = refl
proof_compatible A (Receive x) = refl
proof_compatible A (Choose l r) =
  Prim.simp ((proof_compatible A l), (proof_compatible A r))
proof_compatible A (Offer l r) =
  Prim.simp ((proof_compatible A l), (proof_compatible A r))
"""
KIND = "vox-mixed-1"


def faults(project):
    project.write("duals.ml", SOURCE.replace("plans i)", "plans 0)"))
    project.reject("duals", "wrong-index", "V201")
    project.write("duals.ml", SOURCE)
    project.write("duals.mli", SIGNATURE.replace(" [@@vox.check]", "", 1))
    project.reject("duals", "not-a-property", "V201")
    project.write("duals.mli", SIGNATURE)

    # Keep both directions correct but discard every outgoing label.
    project.write("duals.ml", SOURCE.replace("Send label -> Receive label", "Send _ -> Receive None"))
    if project.reject("duals", "lost-label", "V302")["path"] != "duals.antt":
        raise ValueError("expected a failure in the involution proof")
    project.write("duals.ml", SOURCE)
    project.write("duals.antt", HAND.replace("= refl", "= ?", 1))
    if project.reject("duals", "bad-element", "V302")["path"] != "duals.antt":
        raise ValueError("cannot use an unchecked hand proof for a batch")


def claims(project):
    project.write("duals.antt", HAND)
    manual = ["Code.safe_partners", "lifted_validate", "law_peer", "proof_compatible"]
    result = prove(project, "duals", manual, "hand", kind=KIND, scheduler=POOL)
    report = project.vox("check", "duals.ml", "-j", project.jobs)
    claims = {c["claim"]: c for fn in report["files"][0]["functions"] for c in fn["claims"]}
    if (claims["lifted_validate"]["using"] != "proof_compatible"
            or claims["proof_compatible"]["file"] != "duals.antt"):
        raise ValueError("wrong origin of the batch theorem")
    if (set(result["written"]) != {"proof_compatible"}
            or result["statements"]["lifted_validate"] != '"vox.Code.Goal_validate"'
            or result["statements"]["proof_compatible"] != '"vox.Code.Goal_compatible"'):
        raise ValueError("expected two exact statements from one authored proof")
    project.edits("duals", "hand", ["hand/Lib.antt", "hand/Code.antt"])

    project.write("duals.antt", LAW)
    auto = ["Code.safe_partners", "Code.check_validate", "Code.check_compatible", "law_peer"]
    generated = prove(project, "duals", auto, kind=KIND, scheduler=POOL)
    call = generated["parallel"]["calls"]["partners"]
    if (call["mapping"]["name"] != "peer" or call["captures"][0]["parameter"] != 1
            or call["mapping"]["types"] != [["param", 0]]
            or '"vox.Code.Parallel.maps"' not in generated["statements"]["Code.safe_partners"]
            or generated["parallel"] != result["parallel"]
            or any(result["native"][name] != value for name, value in generated["native"].items()
                   if name.endswith((".cmx", ".cmi", ".o")))):
        raise ValueError("missing data dependency or changed object")
    project.edits("duals", "duals", ["duals.ml", "duals.mli", "duals.antt",
                  "duals/Code/Parallel.antt", "duals/Code/Checked.antt", "duals/duals.o"])
    record = project.root / "duals/result.json"
    original = record.read_bytes()
    data = json.loads(original)
    data["parallel"]["calls"]["partners"]["mapping"]["name"] = "compatible"
    record.write_text(json.dumps(data))
    project.vox("verify", "--module", "duals.ml", "duals", status=1)
    record.write_bytes(original)
    cold = project.vox("build", "duals.ml", "-j", project.jobs)
    hot = project.vox("build", "duals.ml", "-j", "1")
    if (cold["reused"] or not hot["reused"] or cold["claims"] != generated["claims"]
            or hot["parallel"] != generated["parallel"]):
        raise ValueError("different evidence on repeated build")


def check(project):
    for name in ("duals.ml", "duals.mli", "duals.antt", "main.ml", "tests/native.ml"):
        shutil.copyfile(HERE / name, project.root / Path(name).name)
    faults(project)
    claims(project)
    compare(project, "duals", ("duals",))
    run(project, "duals", ("duals",), "main", "offer (receive url, send page)\nsend ?\n")
    expected = "53646 small plans and 119618 checked positions passed"
    run(project, "duals", ("duals",), "native", expected + "\n")
    print(expected, "at 1, 2, 4 and 8.", flush=True)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-duals-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
