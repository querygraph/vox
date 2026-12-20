"""Start with an installed Vox, two ordinary modules and a blank directory."""
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from programs.check import Project
from station.check import reject

CHECKS = ["Code.check_agrees", "Code.check_available"]
PROOFS = ["proof_full", "law_compact"]


def source(name):
    return (HERE / name).read_text()


def native(project, directory):
    direct = project.root / "ordinary"
    direct.mkdir()
    for file in ("channel.ml", "pack.mli", "pack.ml"):
        shutil.copyfile(project.root / file, direct / file)
        subprocess.run(["ocamlopt.opt", "-O3", "-bin-annot", "-c", file], cwd=direct, check=True)
    for unit in ("channel", "pack"):
        for ext in (".o", ".cmx", ".cmi"):
            if (direct / (unit + ext)).read_bytes() != (directory / (unit + ext)).read_bytes():
                raise ValueError(f"direct compilation differs in {unit}{ext}")
    for name, expected in [("main", "full true, values oak, oak\n"),
                           ("native", "all 9841 short lists and two extra cases passed\n")]:
        subprocess.run(["ocamlopt.opt", "-O3", "-args0", directory / "link.args0",
                        name + ".ml", "-o", name], cwd=project.root, check=True)
        reply = subprocess.check_output(["./" + name], cwd=project.root, text=True, timeout=30)
        if reply != expected:
            raise ValueError(reply)
        print(reply.strip(), flush=True)


def counterexample(project, file, change, call):
    changed = source(file).replace(*change, 1)
    answer = project.vox("diagnose", file, "--run", "--stdin", text=changed, status=1)
    issue, = answer["diagnostics"]
    if (answer["proof"] or issue["code"] != "V110" or issue["data"]["call"] != call
            or issue["data"]["native"] != {"value": False}):
        raise ValueError(f"missing native counterexample for {call}")
    print(call, "returned false.", flush=True)


def automatic(project):
    project.prove("channel", "checked", CHECKS)
    project.reject("channel", "budget", "V402", "--cases", "6")
    counterexample(project, "channel.ml", ("Reading _ -> true", "Reading _ -> false"),
                   "Channel.agrees (Channel.Reading false)")
    project.write("bad.ml", "let f a = match a with None -> false | Some _ -> true [@@vox.check]\n")
    issue = project.reject("bad", "none", "V302")
    if issue["goal"] != "f none" or "vox model bad.ml --goal f" not in issue["message"]:
        raise ValueError(issue)
    project.write("opaque.ml", """let f _ = true [@@vox.check]
let pair (_, _) = true [@@vox.check]
let spine = function [] -> true | _ :: _ -> true [@@vox.check]
""")
    project.prove("opaque", "other", ["Code.check_f", "Code.check_pair", "Code.check_spine"])


def induction(project):
    plain = source("pack.mli").replace(" [@@vox.law]", "")
    project.write("pack.mli", plain)
    issue = project.reject("pack", "automatic", "V302")
    if (issue["path"] != "pack.mli" or issue["function"] != "full" or "∷" not in issue["goal"]):
        raise ValueError("expected the unsolved list case at the public property")
    goal = project.vox("model", "pack.ml", "--goal", "full", "--cases", "0")
    if (goal["proof"] or goal["function"] != "full" or "List (Option A₀)" not in goal["goal"]
            or goal["template"] != "proof_full : Code.Goal_full\nproof_full A₀ p₀ = ?\n"):
        raise ValueError(goal)
    project.write("pack.antt", goal["template"])
    hole = project.reject("pack", "hole", "V302")
    line, column = hole["span"][0]
    if (hole["path"] != "pack.antt" or "⊢ vox.Code.full" not in hole["goal"]
            or goal["template"].encode().splitlines()[line - 1][column:] != b"?"):
        raise ValueError("expected the unsolved proof in the authored file")
    project.write("pack.antt", "proof_full : Code.Goal_full → Code.Goal_full\nproof_full h = h\n")
    weakened = project.reject("pack", "premise", "V301")
    if "exactly" not in weakened.get("error", ""):
        raise ValueError("the conditional proof should pass AnTT and fail the exact type audit")
    project.write("pack.antt", "axiom x : Code.Goal_full\nproof_full : Code.Goal_full\nproof_full = x\n")
    project.reject("pack", "assume", "V301")

    # Removing every value also removes every gap. Prove it, then
    # demand the stronger public law and see where this program fails.
    program = source("pack.ml").replace("let rec compact = function",
                                        "let rec compact (xs : 'a option list) : 'a option list = match xs with")
    program = program.replace("Some x :: rest -> Some x :: compact rest", "Some _ :: rest -> compact rest")
    project.write("pack.ml", program)
    proof = source("pack.antt")
    project.write("pack.antt", proof.split("mod _", 1)[0])
    weak = project.vox("prove", "pack.ml", "--out", "empty", "--cases", "0", "-j", project.jobs)
    if weak["claims"] != ["proof_full"] or weak["axioms"] or weak["kernels"] != ["new", "proved"]:
        raise ValueError("the weaker contract should accept this degenerate program")
    project.write("pack.mli", source("pack.mli"))
    project.reject("pack", "missing-law", "V301")
    project.write("pack.antt", proof)
    issue = project.reject("pack", "discard", "V302")
    if issue["path"] != "pack.antt" or issue["span"][0][0] != 17:
        raise ValueError("expected the inductive step that drops a value")
    project.write("pack.ml", source("pack.ml"))
    counterexample(project, "pack.ml", ("None :: rest -> compact rest", "None :: rest -> None :: compact rest"),
                   "Pack.full (None :: [])")
    pending = project.vox("diagnose", "pack.ml")
    note, = pending["diagnostics"]
    if pending["proof"] or note["code"] != "V303" or note["data"]["goal"] != "Code.Goal_full":
        raise ValueError("the editor cannot approve a hand proof")
    result = project.vox("prove", "pack.ml", "--out", "done", "--cases", "0", "-j", project.jobs)
    preview = project.vox("model", "pack.ml", "--cases", "0")
    if (preview["proof"] or preview["automatic"] or preview["written"] != result["written"]
            or preview["code"] != (project.root / "done/Code.antt").read_text()):
        raise ValueError("the model must include the supplied proof's exact goal")
    if (result["claims"] != PROOFS or result["kernels"] != ["new", "proved"] or result["axioms"]
            or result["statements"]["proof_full"] != '"vox.Code.Goal_full"'
            or result["written"] != {"proof_full": goal["goal"]}
            or goal["goal"] not in (project.root / "done/Code.antt").read_text()
            or result != project.vox("verify", "--module", "pack.ml", "done")):
        raise ValueError("unexpected generated goal or proof")
    project.tamper("pack", "done")
    project.edits("pack", "done", ["pack.mli", "done/pack.cmti", "done/source/pack.antt", "done/source/pack.mli"])


def assembled(project):
    project.write("vox.project.json", source("vox.project.json"))

    def build(expected):
        result = project.vox("build", ".", "--cases", "7", "-j", project.jobs)
        if (result.pop("built") != expected
                or result.pop("reused") != [t for t in ["channel.ml", "pack.ml"] if t not in expected]
                or result["modules"]["channel.ml"]["claims"] != CHECKS
                or result["modules"]["pack.ml"]["claims"] != PROOFS
                or result != project.vox("verify", "--project", ".")):
            raise ValueError("unexpected rebuild, claims or offline result")
        return Path(result["directory"])

    original = build(["channel.ml", "pack.ml"])
    native(project, original)
    project.write("pack.antt", source("pack.antt") + "-- proof edit\n")
    stale = reject(project, "V304", "verify", "--project", ".")
    if stale["changed"] != ["pack.antt"] or build(["pack.ml"]) == original:
        raise ValueError("expected to invalidate just the proof of pack.ml")
    project.write("pack.antt", source("pack.antt"))
    if build([]) != original:
        raise ValueError("did not recover the original project after restoring the proof")
    print("The hand proof edit rechecked only pack.ml.", flush=True)


def check(project):
    for file in ("channel.ml", "pack.ml", "main.ml", "tests/native.ml"):
        project.write(Path(file).name, source(file))
    automatic(project)
    induction(project)
    assembled(project)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-data-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
