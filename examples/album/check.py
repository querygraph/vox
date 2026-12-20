"""Ask for structural induction, then demand preservation as a separate law."""
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from programs.check import Project


def automatic(project):
    text = (HERE / "album.ml").read_text()
    project.write("album.ml", text)
    model = project.vox("model", "album.ml", "--cases", "3")
    steps = [s for s in model["code"].splitlines() if " = Prim.simp " in s]
    if (model["proof"] or model["automatic"] != {"Code.check_filled": "filled"}
            or len(steps) != 1 or steps[0].count("(check_filled ") != 2
            or "Spread" not in steps[0]):
        raise ValueError("expected hypotheses on both children")
    project.prove("album", "automatic", ["Code.check_filled"])
    project.reject("album", "budget", "V402", "--cases", "2")
    goal = project.vox("model", "album.ml", "--goal", "filled", "--cases", "0")
    if "page (Option A₀)" not in goal["goal"] or "Code.Goal_filled" not in goal["template"]:
        raise ValueError("lost the polymorphic goal")

    skipped = text.replace(", fill fallback r)", ", r)")
    project.write("album.ml", skipped)
    issue = project.reject("album", "incomplete", "V302")
    if "Spread" not in issue["goal"] or "Prim.simp" in issue["goal"] or issue["function"] != "filled":
        raise ValueError("failed on the wrong constructor")
    sample = project.vox("diagnose", "album.ml", "--run", status=1)
    witness, = sample["diagnostics"]
    if (witness["code"] != "V110" or witness["data"]["native"] != dict(value=False)
            or "Album.Spread" not in witness["data"]["call"]):
        raise ValueError("missing native counterexample")
    print(witness["data"]["call"], "returned false.", flush=True)


def preservation(project):
    text = (HERE / "album.ml").read_text()
    swapped = text.replace("fill fallback l, fill fallback r", "fill fallback r, fill fallback l")
    project.write("album.ml", swapped)
    project.prove("album", "swapped", ["Code.check_filled"])
    project.write("album.mli", (HERE / "album.mli").read_text())
    project.reject("album", "missing", "V301")
    project.write("album.antt", (HERE / "album.antt").read_text())
    rejected = project.reject("album", "reversed", "V302")
    if rejected["path"] != "album.antt" or "law_fill" not in rejected["message"]:
        raise ValueError("expected the preservation proof to catch the swap")

    project.write("album.ml", text)
    project.prove("album", "verified", ["Code.check_filled", "law_fill"])
    project.tamper("album", "verified")
    built = project.vox("build", "album.ml", "-j", project.jobs, "--cases", "3")
    cached = project.vox("build", "album.ml", "-j", "1", "--cases", "3")
    if built["reused"] or not cached["reused"] or cached["directory"] != built["directory"]:
        raise ValueError("inconsistent build reuse")
    project.run_plain(Path(built["directory"]), ["album"], [
        ("main", "complete false -> true\n(oak, (sky, pine))\n"),
        ("native", "34491 layouts and a spine of depth 1500 with both defaults passed\n"),
    ])


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-album-") as tmp:
        project = Project(Path(tmp), sys.argv[1])
        for name in ("main.ml", "tests/native.ml"):
            shutil.copyfile(HERE / name, project.root / Path(name).name)
        automatic(project)
        preservation(project)
