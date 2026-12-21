"""One installed command for a data proof and a parallel machine proof."""
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from programs.check import Project
from parallel.check import compare, prove, run

SOURCE = (HERE / "timers.ml").read_text()
LAW = (HERE / "timers.antt").read_text()
MACHINE = ["Code.safe_running", "Code.contract_tick", "Code.safe_left",
           "Code.safe_timers", "Code.check_valid"]
DATA = ["Code.check_terminal", "Code.check_closed"]
KIND = "vox-mixed-1"


def faults(project):
    # The pending data law never makes the discarded arithmetic safe.
    for label, old, new, code in [
        ("step", "if running n then tick n else 0", "let _ = tick n in 0", "V110"),
        ("terminal", "update expired Finished = Finished", "update expired Finished = Waiting", "V302"),
    ]:
        project.write("timers.ml", SOURCE.replace(old, new))
        issue = project.reject("timers", label, code)
        failure, = project.vox("diagnose", "timers.ml", "--run", status=1)["diagnostics"]
        data = failure["data"]
        if failure["code"] != "V110" or "native" not in data:
            raise ValueError("expected a native counterexample")
        if label == "step":
            if issue["fault"]["predicate"] != "running" or data["inputs"] != issue["inputs"]:
                raise ValueError("expected the violated precondition at the same input")
        elif "terminal" not in issue["goal"] or data["call"] != "Timers.terminal false":
            raise ValueError("expected a failed property on the typed state")
        print(label, data["inputs"], data["native"], flush=True)

    # A cross-call cannot make an earlier unchecked operation disappear.
    project.write("timers.ml", SOURCE + "\nlet bad state n = update (tick n = 0) state\n")
    project.reject("timers", "connected", "V201")
    project.write("timers.ml", SOURCE)
    project.write("timers.antt", LAW.replace("close (close xs) ≡ close xs", "close (close xs) ≡ xs"))
    if project.reject("timers", "wrong-law", "V302")["path"] != "timers.antt":
        raise ValueError("expected a failure in the handwritten law")
    project.write("timers.antt", LAW)


def manual(project):
    machine = project.vox("model", "timers.ml", "--goal", "tick", "--cases", "0")
    goal = project.vox("model", "timers.ml", "--goal", "terminal", "--cases", "0")
    if "Contract.given" not in machine["goal"] or "Code.Goal_terminal" not in goal["template"]:
        raise ValueError("expected both sorts of goal at a zero case budget")
    extra = """
proof_terminal : Code.Goal_terminal
proof_terminal false = refl
proof_terminal true = refl
"""
    project.write("timers.antt", "from std.Bool use false, true\n" + LAW + extra)
    targets = MACHINE + ["Code.check_closed", "law_close", "proof_terminal"]
    result = prove(project, "timers", targets, "manual", kind=KIND)
    if result["written"] != {"proof_terminal": goal["goal"]}:
        raise ValueError("lost the hand proof of a data goal")
    project.write("timers.antt", LAW)


def check(project):
    for name in ("timers.ml", "timers.mli", "timers.antt", "main.ml", "tests/native.ml"):
        shutil.copyfile(HERE / name, project.root / Path(name).name)
    faults(project)
    manual(project)
    result = prove(project, "timers", MACHINE + DATA + ["law_close"], kind=KIND)
    if (result["groups"]["machine"] != ["running", "tick", "left", "timers", "valid"]
            or result["groups"]["data"] != ["start", "update", "terminal", "close", "done_all", "closed"]
            or result["contracts"]["tick"]["requires"]["name"] != "running"):
        raise ValueError("incorrect model selection")
    project.edits("timers", "timers", ["timers.ml", "timers.mli", "timers.antt",
                  "timers/Code.antt", "timers/Lib.antt", "timers/Code/Parallel.antt",
                  "timers/Code/Contract.antt", "timers/timers.o", "timers/aurox__Parallel.o"])
    first = project.vox("build", "timers.ml", "-j", project.jobs)
    again = project.vox("build", "timers.ml", "-j", "1")
    if (first["reused"] or not again["reused"] or result["groups"] != first["groups"]
            or result["groups"] != again["groups"] or result["claims"] != again["claims"]):
        raise ValueError("changed evidence on reuse")
    compare(project, "timers", ("timers",))
    run(project, "timers", ("timers",), "main", "running, finished, finished\n")
    run(project, "timers", ("timers",), "native", "9841 transition lists and 66305 timer positions passed\n")
    print("9841 transition lists and 66305 timer positions passed at 1, 2, 4 and 8.", flush=True)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-timers-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
