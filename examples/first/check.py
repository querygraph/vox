"""Exercise the installed authoring command with no Lean on the proof path."""
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def check(project, jobs):
    # A Lean dependency must fail even when the caller has a working copy.
    for name in ("lean", "leanchecker", "lake"):
        exe = project / name
        exe.write_text("#!/bin/sh\necho invoked > unexpected-lean\nexit 47\n")
        exe.chmod(0o755)
    os.environ["PATH"] = str(project) + os.pathsep + os.environ["PATH"]
    for file in ("Spec.antt", "Law.antt", "decision.ml", "main.ml"):
        shutil.copyfile(Path(__file__).with_name(file), project / file)

    def prove(out, expected=0):
        command = ["vox", "prove", project, "--out", out, "-j", jobs, "--json"]
        env = os.environ.copy()
        # The private findlib.conf tests linkage. Dune also needs its own
        # compiler packages when building the typed reader.
        env.pop("OCAMLFIND_CONF", None)
        p = subprocess.run(command, env=env, cwd=project, capture_output=True, text=True)
        if (project / "unexpected-lean").exists() or p.returncode != expected:
            raise ValueError(f"{command} returned {p.returncode}: {p.stdout[-1800:]} {p.stderr}")
        return json.loads(p.stdout)

    out = project / "checked"
    result = prove(out)
    model = out / "Lib.antt"
    if (result != json.loads((out / "result.json").read_bytes())
            or result["format"] != "vox-law-1" or result["project"] != "decision"
            or result["kernels"] != ["new", "proved"] or result["axioms"]
            or result["claims"] != ["agrees", "law"]
            or result["model"] != digest(model)
            or set(result["native"]) != {"decision" + ext for ext in (".o", ".cmt", ".cmi", ".cmx")}
            or any(digest(out / k) != v for k, v in (result["sources"] | result["native"]).items())):
        raise ValueError("the report does not bind the checked program")
    subprocess.run(["ocamlfind", "ocamlopt", "-package", "aurox", "-linkpkg", "-I", "checked",
                    "checked/decision.cmx", "main.ml", "-o", "first"], cwd=project, check=True)
    if subprocess.check_output(["./first"], cwd=project, text=True) != "Cleo\n":
        raise ValueError("expected only Cleo")
    print("Cleo. Both AnTT kernels checked agrees and law.", flush=True)

    for name, file, old, new, code in [
        ("swapped", "decision.ml", "match granted, expired", "match expired, granted", "V201"),
        ("expired", "decision.ml", "true, true -> false", "true, true -> true", "V302"),
        ("claim", "Law.antt", "≡ false", "≡ true", "V302"),
    ]:
        source = project / file
        text = source.read_text()
        if text.count(old) != 1:
            raise ValueError(f"update the {name} exercise")
        source.write_text(text.replace(old, new))
        trial = project / name
        fault = prove(trial, expected=1)
        if (fault["diagnostics"][0]["code"] != code or (trial / "result.json").exists()
                or (trial / "decision.o").exists() or (trial / "decision.cmx").exists()):
            raise ValueError(f"incorrect handling of {name}: {fault}")
        print(f"Rejected {name} ({code})", flush=True)
        source.write_text(text)
    if prove(out, expected=2)["category"] != "tool" or digest(model) != result["model"]:
        raise ValueError("overwrote an earlier result")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="first-vox-") as root:
        check(Path(root).resolve(), sys.argv[1])
