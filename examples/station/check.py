"""Build a complete project in an empty directory with an installed command."""
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from programs.check import Project
from parallel.check import SCHEDULER

TARGETS = ["fan.ml", "lamp.ml", "sensor.ml"]
SHARED = TARGETS[:2]
BATCH = TARGETS[2:]
LINK = ["wire.cmx", "fan.cmx", "lamp.cmx", "aurox.cmx", "aurox__Parallel.cmx", "sensor.cmx"]
CLAIMS = {"fan.ml": ["Link.Provider.law_level", "Link.check_cooling"],
          "lamp.ml": ["Link.Provider.law_level", "Link.check_visible"],
          "sensor.ml": ["Code.safe_at_least", "Code.safe_hot", "Code.check_ordered", *SCHEDULER]}
MANIFEST = "vox.project.json"


def check(project, expected):
    report = project.vox("check", ".", "-j", project.jobs)
    if report["format"] != "vox-project-check-1" or not report["proof"]:
        raise ValueError("expected a checked project")
    result = report["project"]
    for file, item in zip(TARGETS, report["checks"], strict=True):
        units = item["files"]
        if (units[-1]["file"] != file or item["reused"] != (file not in expected)
                or item["key"] != result["modules"][file]["key"]
                or item["evidence"]["claims"] != CLAIMS[file]):
            raise ValueError("inconsistent report for " + file)
        if file in SHARED:
            provider, _ = units
            law, = provider["functions"][0]["claims"]
            if law["file"] != "wire.antt" or law["origin"] != "companion":
                raise ValueError("missing the source of the shared law")
    print("Checked all three targets and both uses of wire.antt.", flush=True)
    return verified(project, result, expected)


def build(project, expected, *options):
    result = project.vox("build", ".", "-j", project.jobs, *options)
    return verified(project, result, expected)


def verified(project, result, expected):
    reused = [unit for unit in TARGETS if unit not in expected]
    if (result.pop("built") != expected or result.pop("reused") != reused
            or not set(result.pop("recompiled")) <= set(expected)
            or result["format"] != "vox-project-2" or result["link"] != LINK
            or {k: v["claims"] for k, v in result["modules"].items()} != CLAIMS
            or result != project.vox("verify", "--project", ".", result["directory"])):
        raise ValueError("wrong selection, claims, link order or verification")
    print("Built", expected, "reused", reused, flush=True)
    return result


def native(project, result):
    directory = Path(result["directory"])
    link = ["-args0", directory / "link.args0"]
    for client, expected in [("main", "hot true, fan true, lamp true\n"),
                              ("native", "controls and 30 batches passed\n")]:
        subprocess.run(["ocamlopt.opt", "-O3", *link, client + ".ml", "-o", client],
                       cwd=project.root, check=True, env=project.env)
        for jobs in (1, 2, 4, 8):
            env = dict(project.env, LEANOX_MAX_DOMAINS=str(jobs))
            answer = subprocess.check_output(["./" + client], cwd=project.root, env=env,
                                             timeout=60, text=True)
            if answer != expected:
                raise ValueError(f"wrong result with {jobs} domains")
    print("Both clients passed at capacities 1, 2, 4, 8.", flush=True)


def reject(project, code, *args):
    result = project.vox(*args, status=1)
    issue = result.get("diagnostics", [result])[0]
    if issue["code"] != code or result.get("proof") or result.get("directory"):
        raise ValueError(f"wrong diagnosis for {args}: {result}")
    return issue


def edits(project, baseline):
    for name, targets in [("lamp.ml", ["lamp.ml"]), ("wire.mli", SHARED), ("wire.antt", SHARED)]:
        old = (HERE / name).read_text()
        comment = "-- edit" if name.endswith(".antt") else "(* edit *)"
        project.write(name, old + comment + "\n")
        changed = reject(project, "V304", "verify", "--project", ".")
        if changed["changed"] != [name]:
            raise ValueError("wrong stale source")
        changed = build(project, targets)
        if changed["directory"] == baseline["directory"]:
            raise ValueError("edit did not change its identity")
        project.write(name, old)
        if build(project, []) != baseline:
            raise ValueError("failed to reuse the exact original")

    # Swap to a different wiring convention. Both clients still work.
    project.write("wire.ml", "let level (bit : bool) = bit\n")
    straight = build(project, SHARED)
    if straight["native"]["wire.cmx"] == baseline["native"]["wire.cmx"]:
        raise ValueError("different wiring compiled to the same implementation")
    native(project, straight)
    fresh = build(project, TARGETS, "--out", "clean")
    if {**fresh, "directory": straight["directory"]} != straight:
        raise ValueError("incremental and fresh projects disagree")
    native(project, fresh)
    print("A clean project reproduced the incremental project.", flush=True)

    project.write("wire.ml", "let level x = x && false\n")
    reject(project, "V302", "check", ".", "-j", project.jobs)
    reject(project, "V302", "build", ".", "-j", project.jobs)
    project.write("wire.ml", "let level (bit : bool) = bit\n")
    if project.vox("verify", "--project", ".") != straight:
        raise ValueError("failure displaced the last good selection")
    project.write("wire.ml", (HERE / "wire.ml").read_text())
    if build(project, []) != baseline:
        raise ValueError("failed to restore the original project")


def damaged(project, report):
    directory = Path(report["directory"])
    proof = directory.parent.parent / report["modules"]["sensor.ml"]["key"] / "proof"
    files = [directory / p for p in report["native"]]
    files += [directory / "project.json", directory / "link.args0", proof / "Code.antt", proof / "log",
              proof / "sensor.cmx", proof.parent / "inputs.json"]
    for file in files:
        data = file.read_bytes()
        try:
            file.write_bytes(data + b"x")
            reject(project, "V301", "verify", "--project", ".")
            if file.name in ("wire.cmx", "link.args0", "Code.antt"):
                reject(project, "V301", "build", ".", "-j", project.jobs)
                reject(project, "V301", "check", ".", "-j", project.jobs)
        finally:
            file.write_bytes(data)
    extra = directory / "unused.cmi"
    extra.write_bytes(b"")
    reject(project, "V301", "verify", "--project", ".")
    extra.unlink()
    link = directory / "wire.o"
    actual = project.root / "real.o"
    link.rename(actual)
    try:
        link.symlink_to(actual)
        reject(project, "V301", "verify", "--project", ".")
    finally:
        link.unlink()
        actual.rename(link)
    print("Rejected", len(files) + 2, "project and module evidence edits.", flush=True)


def run(project):
    project.env.pop("OCAMLPARAM", None)
    for source in HERE.iterdir():
        if source.suffix in (".ml", ".mli", ".antt") or source.name == MANIFEST:
            shutil.copyfile(source, project.root / source.name)
    shutil.copyfile(HERE / "tests/native.ml", project.root / "native.ml")
    original = project.vox("build", "lamp.ml", "--using", "wire.ml", "-j", project.jobs)
    baseline = check(project, ["fan.ml", "sensor.ml"])
    if check(project, []) != baseline:
        raise ValueError("project report changed on reuse")
    reject(project, "V301", "check", ".", "--using", "wire.ml")
    reject(project, "V301", "check", ".", "--timeout", "1")
    if original["reused"] or original["key"] != baseline["modules"]["lamp.ml"]["key"]:
        raise ValueError("expected reuse across file and directory commands")
    if build(project, [], "-j", "1") != baseline:
        raise ValueError("jobs changed a successful proof")
    native(project, baseline)
    for name in ("wire.ml", "wire.mli", "wire.antt", "lamp.ml"):
        (project.root / name).unlink()
        try:
            issue = reject(project, "V304", "verify", "--project", ".")
            if issue["changed"] != [name]:
                raise ValueError("did not identify the removed file")
        finally:
            shutil.copyfile(HERE / name, project.root / name)
    env = dict(project.env, ANTT_CONTAINER="unavailable", ANTT="/no/antt", RATTLE="/no/src")
    checked = subprocess.check_output(["vox", "verify", "--project", "."], cwd=project.root,
                                      env=env, text=True)
    if baseline["directory"] not in checked:
        raise ValueError("offline result not reported")
    edits(project, baseline)
    damaged(project, baseline)
    if build(project, []) != baseline or (project.root / "unexpected-lean").exists():
        raise ValueError("changed result or unexpected Lean command")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox station ") as tmp:
        run(Project(Path(tmp), sys.argv[1]))
