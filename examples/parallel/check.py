"""Use only the installed command, native compiler and published link objects."""
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from programs.check import Project

RUNTIME = ["aurox", "aurox__Parallel"]
SCHEDULER = ["Code.Parallel." + name for name in (
    "count_ok", "range_ok", "slots_ok", "duplicate", "missing", "leaked",
    "indexed", "disjoint", "cursor_safe", "fresh", "joined", "init_ok")]
READINGS = ["Code.safe_raise_one", "Code.safe_adjust", "Code.check_monotone",
            "Code.safe_peaks", "Code.safe_accept", "Code.safe_copy", "law_copy"]


def prove(project, name, claims, out=None, *, kind="vox-parallel-1", scheduler=SCHEDULER, units=RUNTIME):
    out = out or name
    source = name + ".ml"
    model = project.vox("model", source)
    result = project.vox("prove", source, "--out", out, "-j", project.jobs)
    folder = project.root / out
    if (model["proof"] or result["format"] != kind
            or model["parallel"] != result["parallel"]
            or result["claims"] != claims + scheduler
            or result["parallel"]["scheduler"] != scheduler
            or result["parallel"]["runtime"] != [n + ".cmx" for n in units]
            or result["kernels"] != ["new", "proved"] or result["axioms"]
            or not (folder / "Code.antt").read_text().startswith(model["code"])
            or any((folder / p).read_text() != s for p, s in model["support"].items())
            or result != project.vox("verify", "--module", source, out)):
        raise ValueError("inconsistent client, scheduler or replay")
    saved = json.loads((folder / "native.json").read_bytes())
    for key, digest in saved["parallel"]["objects"].items():
        if result["native"][key] != digest:
            raise ValueError("runtime mismatch in " + key)
    print(out, len(claims), "client claims and", len(scheduler), "scheduler claims passed.", flush=True)
    return result


def readings(project):
    safety = [claim.replace("check_", "safe_") for claim in READINGS if claim.startswith("Code.")]
    initial = prove(project, "samples", safety, out="initial")
    if initial["parallel"]["calls"]["monotone"]["requiresTrue"]:
        raise ValueError("safety was mistaken for a Boolean contract")
    for name in ("samples.mli", "samples.antt"):
        shutil.copyfile(HERE / name, project.root / name)
    result = prove(project, "samples", READINGS)
    calls = result["parallel"]["calls"]
    if (not calls["monotone"]["requiresTrue"] or calls["peaks"]["lengthParameter"] != 0
            or [x["name"] for x in calls["peaks"]["captures"]] != ["left", "right"]
            or [bytes(x["message"]) for x in calls["accept"]["failures"]]
            != [b"negative reading", b"missing reading"]
            or '"Prim.⊥"' not in result["statements"]["Code.safe_adjust"]
            or '"Prim.Unit"' not in result["statements"]["Code.safe_accept"]
            or '"vox.Code.Parallel.Verified"' not in result["statements"]["law_copy"]):
        raise ValueError("lost a worker, effect, capture or property")
    files = ["samples.ml", "samples.mli", "samples.antt"]
    files.extend("samples/" + p for p in [*result["native"], *result["modules"], *result["sources"],
                                         "log", "result.json", "native.json"])
    project.edits("samples", "samples", files)
    print("Rejected", len(files), "edits to the application, proofs, runtime and evidence.", flush=True)
    ml, mli, law = [(HERE / ("samples." + ext)).read_text() for ext in ("ml", "mli", "antt")]
    project.write("samples.ml", ml + "\nlet other " + ml.split("let copy ")[1])
    project.write("samples.mli", mli + "val other : 'a iarray -> 'a iarray\n")
    project.write("samples.antt", law.replace("Code.copy", "Code.other"))
    project.reject("samples", "different-function", "V301")
    for ext, text in zip(("ml", "mli", "antt"), (ml, mli, law), strict=True):
        project.write("samples." + ext, text)


def handwritten(project):
    proof = (project.root / "pair.antt")
    original = proof.read_text()
    proof.unlink()
    project.reject("pair", "open", "V302")
    goal = project.vox("model", "pair.ml", "--goal", "covered")
    if ("Code.finish_covered" not in goal["template"] or "λ i live. ?" not in goal["template"]
            or "Parallel.Safe" not in goal["goal"]):
        raise ValueError("the template should ask for just the callback")
    proof.write_text(goal["template"])
    error = project.reject("pair", "hole", "V302")
    if error["path"] != "pair.antt":
        raise ValueError("missing callback location")
    proof.write_text(original)
    result = prove(project, "pair", ["proof_covered"])
    if result["statements"]["proof_covered"] != '"vox.Code.Goal_covered"':
        raise ValueError("the handwritten proof changed the goal")
    for name in RUNTIME:
        for ext in (".cmi", ".cmx", ".o"):
            path = name + ext
            if (project.root / "samples" / path).read_bytes() != (project.root / "pair" / path).read_bytes():
                raise ValueError("different scheduler builds in two clients")


def compare(project, runtime, callers, *, units=RUNTIME):
    root = project.root
    ordinary = root / "direct"
    ordinary.mkdir()
    # Give an independent caller only the runtime's interfaces and
    # optimizer metadata. It cannot see the first caller's objects.
    for stem in units:
        for ext in (".cmi", ".cmx"):
            shutil.copyfile(root / runtime / (stem + ext), ordinary / (stem + ext))
    for name in callers:
        for ext in (".mli", ".ml"):
            unit = name + ext
            if (root / unit).is_file():
                shutil.copyfile(root / unit, ordinary / unit)
                subprocess.run(["ocamlopt.opt", "-O3", "-bin-annot", "-c", unit],
                               cwd=ordinary, env=project.env, check=True)
        for ext in (".cmi", ".cmx", ".o"):
            unit = name + ext
            if (root / name / unit).read_bytes() != (ordinary / unit).read_bytes():
                raise ValueError("different native object for " + unit)


def run(project, runtime, callers, client, expected, *, units=RUNTIME):
    command = ["ocamlopt.opt", "-O3", "-I", runtime,
               *(runtime + "/" + unit + ".cmx" for unit in units)]
    for name in callers:
        command.extend(["-I", name, f"{name}/{name}.cmx"])
    subprocess.run([*command, client + ".ml", "-o", client], cwd=project.root, check=True)
    for n in (1, 2, 4, 8):
        env = dict(project.env, LEANOX_MAX_DOMAINS=str(n))
        output = subprocess.check_output(["./" + client], cwd=project.root, env=env, text=True, timeout=60)
        if output != expected:
            raise ValueError(f"wrong result at capacity {n}: {output}")


def native(project):
    compare(project, "samples", ("samples", "pair"))
    shutil.copyfile(HERE / "tests/native.ml", project.root / "native.ml")
    run(project, "samples", ["samples"], "main",
        "first 42, last at limit true\nnegative reading\nmissing reading\n")
    run(project, "samples", ["samples", "pair"], "native",
        "empty, edges, aliases, polymorphism and pairs passed\n")
    print("Byte-identical builds. Both clients passed at capacities 1, 2, 4, 8.", flush=True)


def failures(project):
    source = (HERE / "limits.ml").read_text()
    first = 'if i = 0 then invalid_arg "first"'
    later = 'if i = 0 && 1 < Iarray.length readings then Iarray.get readings 1 + 1'
    for name, body, position, raised in [
        ("earlier", source, 1, 0),
        ("later", source.replace(first, later).replace("else Iarray.get readings i + 1",
                                                       'else invalid_arg "first"'), 0, 1),
    ]:
        project.write("limits.ml", body)
        fault = project.reject("limits", name, "V110")["fault"]
        test = project.vox("diagnose", "--module", "limits.ml", "--run", status=1)
        data = test["diagnostics"][0]["data"]
        if (data["fault"] != fault or fault["position"] != position
                or fault["kind"] != "overflow" or data["firstFailure"] != raised
                or data["observed"]["value"] != data["target"]["minimum"]
                or data["native"] != dict(exception="Invalid_argument", message=list(b"first"))):
            raise ValueError("worker and publication were conflated")
    small = project.vox("diagnose", "--module", "limits.ml", "--run", "--max-elements", "2", status=1)
    data = small["diagnostics"][0]["data"]
    if "native" in data or data["skipped"] != dict(elements=4, limit=2):
        raise ValueError("replay allocation budget was ignored")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-parallel-") as tmp:
        project = Project(Path(tmp), sys.argv[1])
        project.env.pop("OCAMLPARAM", None)
        for name in ("samples.ml", "pair.ml", "pair.antt", "main.ml"):
            shutil.copyfile(HERE / name, project.root / name)
        readings(project)
        handwritten(project)
        native(project)
        failures(project)
