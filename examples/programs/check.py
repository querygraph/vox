"""Run the published command surface in a blank, isolated client."""
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent


def digest(file):
    return hashlib.sha256(file.read_bytes()).hexdigest()


class Project:
    def __init__(self, root, jobs):
        self.root = root
        self.jobs = jobs
        self.env = os.environ.copy()
        self.env.pop("OCAMLFIND_CONF", None)
        self.env["PATH"] = str(root) + os.pathsep + self.env["PATH"]
        for name in ("lean", "lake", "leanchecker"):
            exe = root / name
            exe.write_text("#!/bin/sh\necho invoked > unexpected-lean\nexit 47\n")
            exe.chmod(0o755)

    def write(self, name, text):
        (self.root / name).write_text(text)

    def vox(self, *args, status=0, text=None, timeout=180):
        p = subprocess.run(["vox", *args, "--json"], cwd=self.root, env=self.env, input=text,
                           capture_output=True, text=True, timeout=timeout)
        if p.returncode != status or (self.root / "unexpected-lean").exists():
            raise ValueError(f"unexpected result for {args}: {p.returncode} {p.stdout[:1400]} {p.stderr[-900:]}")
        return json.loads(p.stdout)

    def prove(self, name, folder, expected):
        model = self.vox("model", name + ".ml")
        if model["proof"] or model["capture"]["unit"] != name.capitalize():
            raise ValueError("a model must identify the unit without claiming proof")
        out = self.root / folder
        extensions = [".o", ".cmt", ".cmi", ".cmx"]
        if (self.root / (name + ".mli")).exists():
            extensions.append(".cmti")
        result = self.vox("prove", name + ".ml", "-j", self.jobs, "--out", folder)
        if (result != json.loads((out / "result.json").read_bytes())
                or result["format"] != "vox-module-1" or result["project"] != "module"
                or result["kernels"] != ["new", "proved"] or result["axioms"]
                or set(result["claims"]) != set(expected)
                or set(result["targets"]) != set(expected)
                or set(result["statements"]) != set(expected)
                or result["code"] != digest(out / "Code.antt")
                or model["code"] != (out / "Code.antt").read_text()
                or result["model"] != digest(out / "Lib.antt")
                or result["log"] != digest(out / "log")
                or set(result["native"]) != {name + ext for ext in extensions}
                or any(digest(out / k) != v for k, v in (result["sources"] | result["native"]).items())):
            raise ValueError("the result does not bind the models, statements, sources and objects")
        for claim, fn in result["targets"].items():
            target = "admit₀" + fn if claim == "Code.calls_" + fn else fn
            if f'"vox.Code.{target}"' not in result["statements"][claim]:
                raise ValueError(f"missing reference to {fn}")
        verified = self.vox("verify", "--module", name + ".ml", folder)
        if result != verified:
            raise ValueError("offline result differs from proof")
        print(name, "passed", ", ".join(result["claims"]), flush=True)

    def edits(self, source, folder, files, *using):
        for file in files:
            path = self.root / file
            original = path.read_bytes()
            try:
                if file.endswith(".json"):
                    data = json.loads(original)
                    data["extra"] = "unaccounted"
                    path.write_text(json.dumps(data))
                else:
                    path.write_bytes(original + b" ")
                bad = self.vox("verify", "--module", source + ".ml", *using, folder, status=1)
                if bad.get("code") != "V301":
                    raise ValueError(f"unexpected result for changed {file}: {bad}")
            finally:
                path.write_bytes(original)
        self.vox("verify", "--module", source + ".ml", *using, folder)

    def tamper(self, source, folder):
        saved = ["Code.antt", "Lib.antt", "log", "native.json", "result.json",
                 *(source + ext for ext in (".cmx", ".cmi", ".o", ".cmt")), "source/" + source + ".ml"]
        files = [source + ".ml", source + ".antt", *(folder + "/" + f for f in saved)]
        self.edits(source, folder, files)
        print(f"Offline verification rejected all {len(files)} source and evidence edits.", flush=True)

    def compare_objects(self, checked, units):
        """The checked folder also has the interfaces of Aurox for a module that uses it."""
        with tempfile.TemporaryDirectory(dir=self.root) as tmp:
            fresh = Path(tmp)
            for unit in units:
                for suffix in (".mli", ".ml"):
                    name = unit + suffix
                    if suffix == ".mli" and not (self.root / name).exists():
                        continue
                    shutil.copyfile(self.root / name, fresh / name)
                    subprocess.run(["ocamlopt.opt", "-O3", "-bin-annot", "-I", checked, "-c", name],
                                   cwd=fresh, check=True)
                for suffix in (".cmi", ".cmx", ".o"):
                    if digest(fresh / (unit + suffix)) != digest(checked / (unit + suffix)):
                        raise ValueError(f"native mismatch in {unit}{suffix}")

    def run_plain(self, checked, units, expected, *, project=False):
        """Link ordinary OxCaml clients outside the proof, with no runtime library."""
        self.compare_objects(checked, units)
        if project:
            args = ["-args0", checked / "link.args0"]
        else:
            args = ["-I", checked, *(checked / (unit + ".cmx") for unit in units)]
        for name, output in expected:
            subprocess.run(["ocamlopt.opt", "-O3", *args, name + ".ml", "-o", name],
                           cwd=self.root, check=True)
            answer = subprocess.check_output(["./" + name], cwd=self.root, text=True, timeout=30)
            if answer != output:
                raise ValueError(f"wrong output for {name}: {answer}")
            print(answer.strip(), flush=True)

    def run_native(self, folder, units, expected):
        checked = self.root / folder
        self.compare_objects(checked, units)
        subprocess.run(["ocamlfind", "ocamlopt", "-O3", "-package", "aurox", "-linkpkg",
                        "-I", checked, *(checked / (unit + ".cmx") for unit in units),
                        "main.ml", "-o", "run"], cwd=self.root, check=True)
        for jobs in (1, 2, 4, 8):
            result = subprocess.check_output(["./run"], cwd=self.root, text=True,
                                             env=dict(os.environ, LEANOX_MAX_DOMAINS=str(jobs)))
            if result != expected:
                raise ValueError(f"wrong output with {jobs} domains: {result}")
        print(folder, "matched direct compilation on 1, 2, 4, 8 domains.", expected.strip(), flush=True)

    def replay(self, name, kind, *, out=None):
        failure = self.reject(name, out or kind, "V110")
        issue, = self.vox("diagnose", name + ".ml", "--run", status=1)["diagnostics"]
        d = issue["data"]
        if (issue["code"] != "V110" or d["inputs"] != failure["inputs"]
                or d["fault"]["kind"] != kind or d["native"] != d["observed"]):
            raise ValueError("the native and modeled results must agree")
        print(d["message"], flush=True)
        return d


    def reject(self, name, reason, code, *more):
        folder = self.root / reason
        result = self.vox("prove", name + ".ml", "--out", reason, "-j", self.jobs, *more, status=1)
        problems = result.get("diagnostics", [result])
        fault = problems[0]
        if reason == "false-check" and [p["path"] for p in problems] != ["signals.ml", "signals.antt"]:
            raise ValueError(f"expected both the automatic and handwritten failures: {problems}")
        if (fault.get("code") != code or (folder / "result.json").exists()):
            raise ValueError(f"wrong rejection for {reason}: {result}")
        if any(folder.glob("*.o")) or any(folder.glob("*.cmx")):
            raise ValueError(f"published a native object after {reason}")
        print("Rejected", reason, code, flush=True)
        return fault


def native(root):
    shutil.copyfile(HERE / "main.ml", root / "main.ml")
    subprocess.run(["ocamlfind", "ocamlopt", "-O3", "-package", "aurox", "-linkpkg",
                    "-I", "checked", "checked/shapes.cmx", "main.ml", "-o", "forest"],
                   cwd=root, check=True)
    for jobs in (1, 2, 4, 8):
        output = subprocess.check_output(["./forest"], cwd=root, text=True,
                                         env=dict(os.environ, LEANOX_MAX_DOMAINS=str(jobs)))
        if output != "c\na\nd\n":
            raise ValueError(f"wrong native observation at capacity {jobs}")
    print("Native results in input order at capacities 1, 2, 4, 8.", flush=True)


def interfaces(project, expected):
    name = "signals"
    ml, mli, proof = (name + suffix for suffix in (".ml", ".mli", ".antt"))
    source = (HERE / ml).read_text().replace(" [@@vox.check]", "")
    signature = (HERE / mli).read_text()
    law = (HERE / proof).read_text()
    project.write(ml, source)
    project.write(mli, signature)

    project.prove(name, "public", expected)
    folder = project.root / "public"
    saved = json.loads((folder / "native.json").read_bytes())
    unit = saved["unit"]
    api = saved["signature"]
    crc = api["digest"]
    if (api["unit"] != unit or
            any(x["imports"][unit] != crc or x["interfaces"][unit] != digest(folder / "signals.cmi")
                for x in (api, saved)) or
            {d["name"] for d in api["declarations"]} != {"aspect", "drive", "cycles", "hold_blocks"}):
        raise ValueError("compiled interface differs from public declarations")
    if b"pub advance " in (folder / "Code.antt").read_bytes():
        raise ValueError("made a private helper public")

    project.edits(name, "public", [mli, "public/source/" + mli, "public/signals.cmti"])
    (project.root / mli).unlink()
    project.vox("verify", "--module", ml, "public", status=1)
    project.write(mli, signature)
    project.write(ml, (HERE / ml).read_text())
    project.vox("verify", "--module", ml, "mixed", status=1)
    project.write(ml, source)
    print("Rejected five signature edits, additions and removals.", flush=True)

    def failure(reason, code, path):
        result = project.reject(name, reason, code)
        if result["path"] != path:
            raise ValueError(f"wrong location for {reason}: {result}")
        return result

    (project.root / proof).unlink()
    failure("missing-law", "V301", mli)
    project.write(proof, law.replace("aspect, drive", "aspect, drive, advance")
                  .replace("≡ drive a commands", "≡ drive (advance true true a) commands"))
    failure("private-helper", "V302", proof)
    project.write(proof, law)
    project.write(ml, source.replace("enabled && not held", "enabled || not held"))
    fault = failure("signature-check", "V302", mli)
    if fault.get("goal") != "hold_blocks true Stop" or fault["span"][0][0] != 5:
        raise ValueError("missing failed case or wrong marker")
    project.write(ml, source)
    project.write(mli, signature.replace("cycles : aspect", "cycles : bool"))
    project.reject(name, "signature-type", "V202")
    project.write(mli, signature.replace("@@vox.law", "@@vox.laws"))
    failure("signature-typo", "V201", mli)
    project.write(mli, signature.replace("val cycles : aspect", "val cycles : (aspect [@vox.check])"))
    failure("nested-signature", "V201", mli)
    project.write(ml, source + "\nlet identity x = x\n")
    project.write(mli, signature + "\nval identity : bool -> bool\n")
    failure("specialization", "V201", mli)


def check(project):
    def reset(name):
        shutil.copyfile(HERE / name, project.root / name)

    for name in ("shapes.ml", "shapes.antt", "signals.ml"):
        reset(name)
    project.prove("shapes", "checked", ["law_mirror", "law_rightmost"])
    project.tamper("shapes", "checked")
    native(project.root)
    proof = project.root / "checked/result.json"
    old = digest(proof)
    project.vox("prove", "shapes.ml", "--out", "checked", status=2)
    if digest(proof) != old:
        raise ValueError("overwrote previous proof")
    automatic = ["Code.check_cycles", "Code.check_hold_blocks"]
    project.prove("signals", "automatic", automatic)
    reset("signals.antt")
    project.prove("signals", "mixed", [*automatic, "law_drive"])

    # Differentiate a broken theorem from an unsupported recursive call.
    shapes = (HERE / "shapes.ml").read_text()
    project.write("shapes.ml", shapes.replace("mirror right, mirror left", "mirror right, mirror right"))
    fault = project.reject("shapes", "lost-subtree", "V302")
    if fault["path"] != "shapes.antt":
        raise ValueError("expected an AnTT source location")
    project.write("shapes.ml", shapes.replace("mirror right, mirror left", "mirror t, mirror left"))
    project.reject("shapes", "nondecreasing", "V201")
    reset("shapes.ml")
    project.write("shapes.antt", """from vox.Code use tree, mirror
from std.Path use ◌≡◌, refl

law_mirror : {A : Type 0} → (t : tree A) → mirror t ≡ t → t ≡ t
law_mirror t _ = refl
""")
    project.reject("shapes", "premise-only", "V301")
    reset("shapes.antt")

    signals = (HERE / "signals.ml").read_text()
    project.write("signals.ml", signals.replace("enabled && not held", "enabled || not held"))
    fault = project.reject("signals", "false-check", "V302")
    if fault["path"] != "signals.ml" or "hold_blocks" not in fault.get("goal", ""):
        raise ValueError("expected an OxCaml property location and the failed case")
    reset("signals.ml")
    project.reject("signals", "budget", "V402", "--cases", "8")
    for name, bad in [
        ("misspelled-attribute", "let f (a : bool) = true [@@vox.chek]"),
        ("nested-attribute", "let f a = let b = not a [@@vox.check] in b"),
        ("partial", "let f = function true -> true"),
        ("effect", "let f x = print_endline x"),
        ("shadowed", "let not a = a\nlet f a = not a"),
        ("unknown-operation", "let f x = Sys.opaque_identity (not x)"),
        ("mutable-cell", "let f x = let r = ref x in !r [@@vox.check]"),
        ("wrong-result", "let f a = Some (not a) [@@vox.check]"),
    ]:
        project.write("broken.ml", bad + "\n")
        project.reject("broken", name, "V201")
    project.write("broken.ml", "let bad x = if x then true else None\n")
    project.reject("broken", "ill-typed", "V202")
    interfaces(project, [*automatic, "law_drive"])


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-programs-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
