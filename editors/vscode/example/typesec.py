"""Run only the packaged TypeSec sources. Never build a user workspace."""
import argparse
from hashlib import sha256
import io
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
from zipfile import ZipFile

HERE = Path(__file__).resolve().parent
DRIVER = HERE.parent / "bin/vox"
ARCHIVE = "2405f6e00c40465b1b536121aea033b5d663475275c71ef21d0e33e692ec570f"
DEMO = "vox_memory"
EXAMPLES = ("memory_agent", DEMO, "memory_consolidation", "core_capability", "rbac_agent",
            "odrl_agent", "provider_integrations", "company_graph_grust_sail", "graph_policy_schema",
            "did_messaging", "typedid_agent_communications")
REPLY = """Reader write denied
Public listing returned B, C and one redacted stub
Public text search returned B, with or without A
Internal text search returned A
Inline, fresh and pooled searches agree
"""
DEPS = "In the OxCaml switch, run opam install 'dune>=3.22' re yojson zarith."


def digest(data):
    return sha256(data).hexdigest()


def unpack(root):
    data = (HERE / "typesec.zip").read_bytes()
    if digest(data) != ARCHIVE:
        raise ValueError("The packaged TypeSec sources changed. Reinstall the Vox extension.")
    with ZipFile(io.BytesIO(data)) as archive:
        archive.extractall(root)
    ts = root / "typesec"
    with ZipFile(DRIVER) as archive:
        # Use this very command's Aurox sources, including parallel.ml.
        archive.extractall(root, members=[p for p in archive.namelist() if p.startswith("source/")])
    source = root / "source"
    for name, folder in (("recall.ml", "vox"), ("verified.ml", "memory")):
        if (ts / folder / name).read_bytes() != (source / "examples/typesec" / name).read_bytes():
            raise ValueError("Vox and TypeSec disagree on " + name)
    # An extension host can inherit OPAM_SWITCH_PREFIX from a different
    # login switch. Use the driver's own discovery and library rules for
    # the native build too, before invoking Dune on the sealed fixtures.
    sys.path.insert(0, str(source / "vox"))
    import doctor
    doctor.environment()
    return ts


def run(root, command, *, text=None, status=0):
    # Proof duration depends on emulation and available cores. The editor
    # cancels the entire process group, including the command's children.
    result = subprocess.run(command, cwd=root, text=True, encoding="utf-8", input=text,
                            capture_output=True)
    if result.returncode != status:
        output = (result.stdout + "\n" + result.stderr).strip()
        raise ValueError(output[-3000:] or f"{Path(command[0]).name} exited {result.returncode}")
    return result.stdout


def native(ts, examples, jobs, emit):
    # A copy in this private project keeps Dune independent of any global
    # Aurox installation. No workspace build file or executable is used.
    import shutil
    shutil.copytree(ts.parent / "source/aurox", ts / "aurox")
    targets = [f"examples/{name}/{name}.exe" for name in examples]
    if DEMO in examples:
        targets.append("vox/test/snapshot.exe")
    emit("step", message="Compiling TypeSec 1.1.0 and Aurox")
    try:
        run(ts, ["dune", "build", "--root", ".", "--cache=disabled", "--profile=release",
                 "-j", str(jobs), *targets])
    except (FileNotFoundError, ValueError) as ex:
        raise ValueError(f"{DEPS}\n{ex}") from ex
    build = ts / "_build/default"
    for name in examples:
        path = Path("examples") / name / name
        actual = run(build, [build / path.with_suffix(".exe")])
        if name == DEMO:
            run(build, [build / "vox/test/snapshot.exe"])
            expected = REPLY
            normalized = actual
        else:
            expected = (ts / "examples/expected" / (name + ".out")).read_text()
            normalized = run(ts, ["/bin/sh", "examples/normalize.sh"], text=actual)
        if normalized != expected:
            raise ValueError("Unexpected output from " + name)
        emit("example", name=name, output=actual, source=(ts / path.with_suffix(".ml")).read_text())


def vox(source, *args, **options):
    # The reviewed examples are identified relative to the driver's source
    # directory. Use the launcher we just extracted from this same VSIX
    # so a diagnostic checks the edits against that exact copy.
    command = [sys.executable, "-I", "-B", "-S", source / "aurox/vox", *args, "--json"]
    return json.loads(run(source, command, **options))


def rejection(source, name, before, after, code, emit):
    path = Path("examples/typesec") / name
    original = (source / path).read_text()
    if original.count(before) != 1:
        raise ValueError("The teaching edit no longer applies")
    text = original.replace(before, after)
    result = vox(source, "diagnose", str(path), "--stdin", text=text, status=1)
    issue, = result["diagnostics"]
    if result["proof"] is not False or issue["code"] != code:
        raise ValueError(f"Expected {code} for {name}. Received {issue.get('code')} · {issue.get('message')}")
    emit("rejected", name=name, source=original, edit=text, issue=issue)


def prove(ts, jobs, emit):
    root = ts.parent
    emit("step", message="Checking two deliberately incorrect disclosures")
    rejection(root / "source", "recall.ml", "disclosure within false", "disclosure within true", "V104", emit)
    rejection(root / "source", "verified.ml", "false, false -> Suppress", "false, false -> Redact", "V103", emit)
    emit("step", message="Checking the original selector and Vermod law in both AnTT kernels")
    spec = root / "vermod"
    inputs = {"recall.ml": ts / "vox/recall.ml", "verified.ml": ts / "memory/verified.ml",
              "Spec.antt": spec / "Spec.antt", "Law.antt": spec / "Law.antt"}
    project = root / "project"
    project.mkdir()
    hashes = {}
    for name, path in inputs.items():
        data = path.read_bytes()
        (project / name).write_bytes(data)
        hashes[name] = digest(data)
    output = root / "checked"
    answer = vox(root / "source", "prove", project, "--recall", "-j", str(jobs), "--out", output)
    verify(answer, output, hashes, json.loads((spec / "request.json").read_bytes()))
    emit("proof", claims=answer["claims"], kernels=answer["kernels"], axioms=answer["axioms"],
         model=answer["model"], files={**{k: p.read_text() for k, p in inputs.items()},
         "Lib.antt": (output / "Lib.antt").read_text()})


def verify(answer, output, hashes, request):
    names = set(answer["claims"])
    if (answer != json.loads((output / "result.json").read_bytes()) or
            answer["format"] != "vox-law-1" or answer["project"] != "recall" or
            answer["rattle"] != request["rattle"] or
            answer["kernels"] != ["new", "proved"] or answer["axioms"] != [] or
            len(names) != 82 or len(answer["claims"]) != 82 or
            not {"source_hidden", "source_order", "source_decision", "law"} <= names or
            set(answer["statements"]) != names or answer["sources"] != hashes or
            answer["statements"]["law"] != request["statements"]["law"] or
            answer["model"] != digest((output / "Lib.antt").read_bytes())):
        raise ValueError("The proof differs from the expected TypeSec and Vermod claims")


def main():
    parser = argparse.ArgumentParser(prog="vox typesec", description=__doc__)
    parser.add_argument("--example", choices=EXAMPLES, help="run just this native program")
    parser.add_argument("--native", action="store_true", help="skip the two edits and the formal proof")
    parser.add_argument("--json", action="store_true", help="emit JSON events with source and evidence")
    parser.add_argument("-j", type=int, default=2, help="build and proof workers")
    args = parser.parse_args()
    if not 1 <= args.j <= 64:
        parser.error("expected 1 to 64 workers")

    def emit(event, **data):
        if args.json:
            print(json.dumps(dict(event=event, **data)), flush=True)
        elif event == "example":
            print("\n" + data["name"] + "\n" + data["output"].rstrip(), flush=True)
        elif event == "rejected":
            print(data["issue"]["code"], data["issue"]["message"], flush=True)
        elif event == "proof":
            print(f"Checked {len(data['claims'])} claims in both AnTT kernels with no axioms.", flush=True)
        else:
            print(data["message"], flush=True)

    examples = [args.example] if args.example else EXAMPLES
    with tempfile.TemporaryDirectory(prefix="vox-typesec-") as folder:
        os.environ.pop("VOX_AUROX", None)
        os.environ.pop("OCAMLPARAM", None)
        os.environ.update(TYPESEC_VOX="1", VOX_JOBS=str(args.j), VOX_OUT=str(Path(folder) / "vox-out"))
        ts = unpack(Path(folder).resolve())
        native(ts, examples, args.j, emit)
        if not (args.example or args.native):
            prove(ts, args.j, emit)
        emit("done", message=f"{len(examples)} native TypeSec {'example' if len(examples) == 1 else 'examples'} matched the expected output.")


if __name__ == "__main__":
    try:
        main()
    except (OSError, KeyError, ValueError, subprocess.SubprocessError) as error:
        sys.exit(str(error))
