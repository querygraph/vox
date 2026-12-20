"""A complete two-unit client with a replaceable provider and live proofs."""
import json
from pathlib import Path
import os
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from programs.check import Project, digest
import rebuild

USING = ("--using", "polarity.ml")
CLAIMS = ["Link.Provider.law_convert", "Proof.law_restored", "Link.linked_restored"]


class Circuit(Project):
    def reset(self):
        for path in HERE.iterdir():
            if path.suffix in (".ml", ".mli", ".antt"):
                shutil.copyfile(path, self.root / path.name)

    def verify(self, folder, *, status=0):
        return self.vox("verify", "--module", "circuit.ml", *USING, folder, status=status)

    def prove(self, folder):
        model = self.vox("model", "circuit.ml", *USING)
        result = self.vox("prove", "circuit.ml", *USING, "--out", folder, "-j", self.jobs)
        out = self.root / folder
        if (model["proof"] or result["format"] != "vox-link-1"
                or model["code"] != (out / "Client.antt").read_text()
                or model["providerCode"] != (out / "Link/Provider/Code.antt").read_text()
                or model["operations"] != ["Provider.Code.convert"]
                or model["hypotheses"] != ["Provider.law_convert"]
                or result["claims"] != CLAIMS or result["kernels"] != ["new", "proved"]
                or result["axioms"] or result != self.verify(folder)):
            raise ValueError("wrong proof, model, linkage or evidence")
        statements = result["statements"]
        if ('"vox.Link.Provider' in statements[CLAIMS[1]]
                or '"vox.Client.restored" "vox.Link.Provider.Code.convert"' not in statements[CLAIMS[2]]):
            raise ValueError("the abstract and concrete theorems do not have the expected forms")
        print(folder, "passed", ", ".join(CLAIMS), flush=True)
        return result

    def reject(self, reason, path, code, *, client="circuit.ml", extra=()):
        p = self.vox("prove", client, *USING, "--out", reason, "-j", self.jobs, *extra, status=1)
        issue = p.get("diagnostics", [p])[0]
        if issue.get("code") != code or path and issue.get("path") != path:
            raise ValueError(f"unexpected rejection for {reason}: {p}")
        out = self.root / reason
        if (out / "result.json").exists() or any(x.suffix in {".cmx", ".o", ".cmi", ".cmt", ".cmti"}
                                                for x in out.glob("*")):
            raise ValueError("failed proof left a linkable output")
        print("Rejected", reason, code, flush=True)
        return issue

    def native(self, folder, expected):
        checked = self.root / folder
        fresh = self.root / (folder + "-ordinary")
        fresh.mkdir()
        for unit in ("polarity", "circuit"):
            for suffix in (".mli", ".ml"):
                name = unit + suffix
                shutil.copyfile(self.root / name, fresh / name)
                subprocess.run(["ocamlopt.opt", "-O3", "-bin-annot", "-c", name], cwd=fresh, check=True)
            for suffix in (".cmi", ".cmx", ".o"):
                if digest(fresh / (unit + suffix)) != digest(checked / (unit + suffix)):
                    raise ValueError(f"native mismatch in {unit}{suffix}")
        subprocess.run(["ocamlfind", "ocamlopt", "-O3", "-package", "aurox", "-linkpkg",
                        "-I", checked, checked / "polarity.cmx", checked / "circuit.cmx",
                        "main.ml", "-o", "run"], cwd=self.root, check=True)
        for jobs in (1, 2, 4, 8):
            result = subprocess.check_output(["./run"], cwd=self.root, text=True,
                                             env=dict(os.environ, LEANOX_MAX_DOMAINS=str(jobs)))
            if result != f"false becomes {expected}, 8190 round trips passed\n":
                raise ValueError(f"wrong output with {jobs} domains: {result}")
        print(folder, "matched both ordinary native builds and passed 8190 trips at 1, 2, 4, 8 domains",
              flush=True)

    def edits(self, folder, result):
        entries = [Path("circuit.ml"), Path("circuit.antt"), Path("polarity.ml"),
                   Path("polarity.mli"), Path("polarity.antt"), Path("circuit.mli")]
        entries.extend(Path(folder) / f for f in [*result["modules"], *result["native"],
                                                  *result["sources"], "native.json", "result.json", "log"])
        for entry in entries:
            file = self.root / entry
            old = file.read_bytes()
            try:
                if file.suffix == ".json":
                    file.write_text(json.dumps({**json.loads(old), "unexpected": True}))
                else:
                    file.write_bytes(old + b" ")
                self.verify(folder, status=1)
            finally:
                file.write_bytes(old)
        self.verify(folder)
        print("Rejected", len(entries), "edits across provider, caller, generated code and replay", flush=True)


def check(project):
    project.reset()
    standalone = project.vox("prove", "polarity.ml", "--out", "provider", "-j", project.jobs)
    if standalone["claims"] != ["law_convert"]:
        raise ValueError("provider does not stand alone")
    inverted = project.prove("inverted")
    project.native("inverted", "true")
    project.edits("inverted", inverted)
    project.write("polarity.ml", "let convert (b : bool) = b\n")
    project.verify("inverted", status=1)
    straight = project.prove("straight")
    project.native("straight", "false")
    if (inverted["statements"] != straight["statements"]
            or inverted["native"]["polarity.o"] == straight["native"]["polarity.o"]
            or any(inverted["modules"][file] != straight["modules"][file]
                   for file in ("Client.antt", "Proof.antt", "Link.antt", "Lib.antt"))):
        raise ValueError("provider substitution changed the client proof or reused an object")

    project.write("polarity.ml", "let convert (_ : bool) = false\n")
    project.reject("constant", "polarity.antt", "V302")
    project.reset()
    law = (HERE / "polarity.antt").read_text()
    project.write("polarity.antt", law.replace("convert (convert b) ≡ b", "convert b ≡ convert b"))
    project.reject("weak", "circuit.ml", "V302")
    project.reset()
    project.write("circuit.antt", "from vox.Link.Provider.Code use convert as leak\n"
                  + (HERE / "circuit.antt").read_text())
    issue = project.reject("private", "circuit.antt", "V302")
    if "private" not in issue["message"]:
        raise ValueError("expected an inaccessible provider")
    project.reset()
    caller = (HERE / "circuit.ml").read_text()
    project.write("circuit.ml", caller.replace("trip (Polarity.convert level)", "trip level"))
    project.reject("one-way", "circuit.antt", "V302")
    project.reset()
    project.write("single.ml", "let cycle b = Polarity.convert (Polarity.convert b) = b [@@vox.check]\n")
    auto = project.vox("prove", "single.ml", *USING, "--out", "automatic", "-j", project.jobs)
    if (auto["claims"] != [CLAIMS[0], "Link.check_cycle"]
            or auto != project.vox("verify", "--module", "single.ml", *USING, "automatic")):
        raise ValueError("automatic cross-unit check failed")
    project.reject("budget", "single.ml", "V402", client="single.ml", extra=("--cases", "1"))
    project.write("single.ml", "let cycle b = Polarity.convert b = b [@@vox.check]\n")
    project.reject("false-cycle", "single.ml", "V302", client="single.ml")
    (project.root / "polarity.mli").unlink()
    project.reject("no-interface", None, "V301")
    operations(project)


def operations(project):
    # No provider proof file. The client requests a finite statement
    # over an enumeration of its own. It calls two of three operations.
    for file in ("bits.mli", "bits.ml", "wave.ml"):
        shutil.copyfile(HERE / "automatic" / file, project.root / file)
    inputs = ("wave.ml", "--using", "bits.ml")
    result = project.vox("prove", *inputs, "--out", "many", "-j", project.jobs)
    if (result["claims"] != ["Link.check_correct"] or result["hypotheses"]
            or result["operations"] != ["Provider.Code.mask", "Provider.Code.invert"]
            or result != project.vox("verify", "--module", *inputs, "many")):
        raise ValueError("did not select exactly the requested operations in signature order")
    print("Two out of three operations verified with no handwritten proof.", flush=True)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-circuit-") as tmp:
        app = Circuit(Path(tmp), sys.argv[1])
        check(app)
        rebuild.exercise(app)
        rebuild.rule(app)
