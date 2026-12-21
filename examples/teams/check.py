"""Import the existing Badge implementation and both kinds of AnTT proof."""
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
LIBRARY = HERE.parent / "records"
sys.path.insert(0, str(HERE.parent))
from parallel.check import compare, run
from pools.check import POOL
from programs.check import Project
from records.check import CLAIMS

USING = ("--using", "badge.ml")
EXPECTED = ["Provider." + name for name in CLAIMS] + [
    "Code.safe_freeze", "Code.check_review", "Code.check_singles", *POOL]


def faults(project):
    source = (HERE / "roster.ml").read_text()
    for name, old, new in [("predicate", "Badge.blocked", "Badge.admitted"),
                           ("wrong-slot", "get groups i", "get groups 0")]:
        project.write("roster.ml", source.replace(old, new))
        project.reject("roster", name, "V201", *USING)
    project.write("roster.ml", source)
    law = (LIBRARY / "badge.antt").read_text()
    project.write("badge.antt", law.replace("= proof_closed A xs", "= ?"))
    if project.reject("roster", "library-hole", "V302", *USING)["path"] != "badge.antt":
        raise ValueError("expected the location of the missing provider proof")
    project.write("badge.antt", law)
    sig = (LIBRARY / "badge.mli").read_text()
    project.write("badge.mli", sig.replace("val blocked", "val revoked"))
    project.reject("roster", "interface", "V202", *USING)
    project.write("badge.mli", sig)


def claims(project):
    project.vox("prove", "badge.ml", "--out", "badge", "-j", project.jobs)
    args = ("roster.ml", *USING)
    model = project.vox("model", *args)
    result = project.vox("prove", *args, "--out", "roster", "-j", project.jobs)
    dep = result["dependency"]
    code = project.root / "roster"
    if (result["format"] != "vox-machine-link-1" or result["claims"] != EXPECTED
            or result["axioms"] or result["kernels"] != ["new", "proved"]
            or result != project.vox("verify", "--module", *args, "roster")
            or model["proof"] or dep != model["dependency"] or dep["families"]["badge"] != "Badge.badge"
            or model["parallel"] != result["parallel"] or model["code"] not in (code / "Code.antt").read_text()
            or model["providerCode"] != (code / "Provider/Code.antt").read_text()
            or set(result["written"]) != {"Provider.proof_closed"}
            or result["statements"]["Provider.proof_closed"] != '"vox.Provider.Code.Goal_closed"'):
        raise ValueError("missing imported proof or inconsistent model")
    ops = {d["name"]: d["uid"] for d in dep["operations"]}
    for name, fn in [("freeze", "suspend_all"), ("review", "closed"), ("singles", "blocked")]:
        mapping = result["parallel"]["calls"][name]["mapping"]
        if (mapping["unit"], mapping["name"], mapping["uid"]) != ("Badge", fn, ops[fn]):
            raise ValueError("wrong signature operation")
    for suffix in ("o", "cmx", "cmi"):
        file = "badge." + suffix
        if (project.root / "badge" / file).read_bytes() != (code / file).read_bytes():
            raise ValueError("different native library")
    project.edits("roster", "roster", ["badge.ml", "badge.mli", "badge.antt", "roster.ml",
                  "roster.mli", "roster/Provider.antt", "roster/Provider/Code.antt",
                  "roster/Code.antt", "roster/Code/Parallel.antt", "roster/badge.o", "roster/roster.o"], *USING)
    cold = project.vox("build", *args, "-j", project.jobs)
    hot = project.vox("build", *args, "-j", "1")
    if cold["reused"] or not hot["reused"] or hot["dependency"] != dep or hot["claims"] != EXPECTED:
        raise ValueError("lost a dependency during reuse")
    print("Checked 34 claims with both installed units.", flush=True)


def check(project):
    for name in ("roster.ml", "roster.mli", "main.ml", "tests/native.ml"):
        shutil.copyfile(HERE / name, project.root / Path(name).name)
    for ext in ("ml", "mli", "antt"):
        file = "badge." + ext
        shutil.copyfile(LIBRARY / file, project.root / file)
    faults(project)
    claims(project)
    units = ("badge", "roster")
    compare(project, "roster", units)
    run(project, "roster", units, "main", "[Ari, Sol] false\n[] false\n[Sol] false\n")
    expected = "2265 teams and 36195 badges passed"
    run(project, "roster", units, "native", expected + "\n")
    print(expected, "at 1, 2, 4 and 8.", flush=True)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-teams-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
