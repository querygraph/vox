"""Prove selected code inside one executable source, then run the real object."""
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from arithmetic.check import scalar
from programs.check import Project

SOURCE = (HERE / "radio.ml").read_text()
CLAIMS = ["Code.safe_nonnegative", "Code.safe_correct", "Code.contract_limit"]


def coverage(p, proof):
    report = p.vox("check", "radio.ml", "-j", p.jobs)
    summary = p.vox("check", "radio.ml", "--summary", "-j", p.jobs)
    built = p.vox("build", "radio.ml", "-j", p.jobs)
    preview = p.vox("model", "radio.ml", "--goal", "limit")
    selection = proof["selections"]
    for item in (report["evidence"], built, preview, summary["targets"][0]):
        if item.get("selections") != selection:
            raise ValueError("inconsistent source selection")
    scope = selection["Radio"]
    if ([r["name"] for r in scope["roots"]] != ["limit"]
            or scope["included"] != ["nonnegative", "correct", "limit"]
            or [(x["kind"], x["name"]) for x in scope["outside"]] != [
                ("function", "display"), ("initializer", None)]
            or summary["counts"]["functions"] != 4 or summary["counts"]["direct"] != 3
            or summary["targets"][0]["without"] != ["display"]):
        raise ValueError("expected three functions in the proof and two omissions")
    recorded = p.root / "radio/result.json"
    raw = recorded.read_bytes()
    try:
        data = json.loads(raw)
        data["selections"]["Radio"]["outside"] = []
        recorded.write_text(json.dumps(data))
        p.vox("verify", "--module", "radio.ml", "radio", status=1)
    finally:
        recorded.write_bytes(raw)
    return report


def changed(p, original):
    extra = "[@@@vox.only correct]\n" + SOURCE
    for update in (extra, SOURCE.replace("only limit", "only nonnegative"),
                   SOURCE.replace("volume %d", "radio %d")):
        p.write("radio.ml", update)
        p.vox("verify", "--module", "radio.ml", "radio", status=1)
    p.write("radio.ml", extra)
    added = p.vox("check", "radio.ml", "-j", p.jobs)
    scope = added["evidence"]["selections"]["Radio"]
    if ([r["name"] for r in scope["roots"]] != ["correct", "limit"]
            or scope["included"] != ["nonnegative", "correct", "limit"]
            or added["reused"] or added["key"] == original["key"]):
        raise ValueError("changed selection with the same dependencies needs new evidence")
    p.write("radio.ml", SOURCE.replace("volume %d", "radio %d"))
    fresh = p.vox("check", "radio.ml", "-j", p.jobs)
    if fresh["key"] == original["key"] or fresh["reused"]:
        raise ValueError("the whole module must be part of the build key")
    p.write("radio.ml", SOURCE)
    if not p.vox("check", "radio.ml", "-j", p.jobs)["reused"]:
        raise ValueError("the restored module should have reusable evidence")
    p.write("bad.ml", SOURCE.replace("then 100 else level", "then 99 else level"))
    issue = p.reject("bad", "quiet", "V110")
    if issue["inputs"] != [101]:
        raise ValueError("expected one request above the maximum")
    p.write("bad.ml", SOURCE.replace("if n < 0 then 0 else n", "if n < 0 then 1 else n"))
    p.reject("bad", "helper", "V110")
    p.write("bad.ml", SOURCE.replace("only limit", "only display"))
    p.reject("bad", "printer", "V201")
    p.write("bad.ml", SOURCE + "let hidden (b : bool) = b [@@vox.check]\n")
    p.reject("bad", "hidden", "V201")


def no_execution(p):
    marker = p.root / "ran-initializer"
    p.write("inert.ml", SOURCE + f"""
let () =
  let channel = open_out {json.dumps(str(marker))} in
  close_out channel
""")
    checked = p.vox("check", "inert.ml", "-j", p.jobs)
    p.vox("verify", "--module", "inert.ml", checked["evidence"]["directory"])
    if marker.exists():
        raise ValueError("checking must not run the program")
    obj = Path(checked["evidence"]["directory"]) / "inert.cmx"
    subprocess.run(["ocamlopt.opt", "-O3", "-I", obj.parent, obj, "-o", "inert"],
                   cwd=p.root, check=True)
    subprocess.run(["./inert"], cwd=p.root, check=True)
    if not marker.exists():
        raise ValueError("the native executable should run the initializer")


def check(p):
    p.write("radio.ml", SOURCE)
    shutil.copyfile(HERE / "tests/native.ml", p.root / "native.ml")
    proof = scalar(p, "radio", CLAIMS, ("Machine", "Linear", "Digits", "Contract"))
    original = coverage(p, proof)
    p.edits("radio", "radio", ["radio.ml", "radio/Code.antt", "radio/radio.o",
                               "radio/native.json", "radio/result.json"])
    p.run_plain(p.root / "radio", ("radio",), [("native", "10003 volume checks passed\n")])
    subprocess.run(["ocamlopt.opt", "-O3", "-I", "radio", "radio/radio.cmx", "-o", "listen"],
                   cwd=p.root, check=True)
    for n in (-7, 35, 113):
        output = subprocess.check_output(["./listen", str(n)], cwd=p.root, text=True)
        if output != f"volume {max(0, min(n, 100))}\n":
            raise ValueError("mismatched executable output")
    changed(p, original)
    no_execution(p)
    print("Changed selection, unchanged proof scope and inert initializers checked.", flush=True)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-radio-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
