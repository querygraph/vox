"""Follow one price rule through a cart, a checkout and a receipt."""
import json
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from programs.check import Project

FILES = ["price.ml", "cart.ml", "checkout.ml", "receipt.ml"]
RULE = "Price.line"
CALLERS = dict(direct=["Cart.total"], indirect=["Checkout.pay", "Receipt.saving"])


def reports(result):
    return {check["files"][-1]["file"]: check for check in result["checks"]}


def proved(p):
    result = p.vox("check", ".", "-j", p.jobs, "--expect", RULE + " requires valid ensures fair",
                   "--review", RULE)
    checks = reports(result)
    if list(checks) != FILES or any(c["reused"] or c["evidence"]["axioms"]
                                   or c["evidence"]["kernels"] != ["new", "proved"] for c in checks.values()):
        raise ValueError("expected one fresh proof of each module")
    relies = {file: sorted(c["evidence"].get("relies", ())) for file, c in checks.items()}
    if relies != {"price.ml": [], "cart.ml": ["Price"], "checkout.ml": ["Cart", "Price"],
                  "receipt.ml": ["Cart", "Price"]}:
        raise ValueError(f"different assumptions {relies}")
    for found in (result["reviews"][0], result["expectations"][0]):
        if found["occurrences"] != 1 or found["callers"] != CALLERS:
            raise ValueError("lost a caller of the price rule")
    p.run_plain(Path(result["project"]["directory"]), ("price", "cart", "checkout", "receipt"),
                [("main", "11310 cents left, 60 saved\n"), ("native", "20402 orders checked\n")], project=True)
    p.vox("verify", "--project", ".")
    print("Proved four modules once each and followed the price rule to", *CALLERS["indirect"], flush=True)
    return result, RULE + "=" + result["reviews"][0]["digest"]


def private_edit(p, digest):
    source = (HERE / "price.ml").read_text()
    p.write("price.ml", source.replace("if quantity >= 10 then quantity * 45 else quantity * 50",
                                       "if quantity < 10 then quantity * 50 else quantity * 40"))
    result = p.vox("check", ".", "-j", p.jobs, "--review", digest)
    project = result["project"]
    if project["built"] != FILES or project["recompiled"] != FILES[1:]:
        raise ValueError("a private edit must leave the proofs of the callers alone")
    p.vox("verify", "--project", ".")
    p.write("price.ml", source)
    print("A deeper discount kept three proofs.", flush=True)


def mistake(p, digest):
    source = (HERE / "price.ml").read_text()
    p.write("price.ml", source.replace("quantity * 50", "quantity * 60").replace("quantity * 45", "quantity * 55"))
    for file in FILES[:2]:
        if p.vox("check", file, "-j", p.jobs)["proof"] is not True:
            raise ValueError("each lower module still keeps its own rule")
    issue = p.vox("check", ".", "-j", p.jobs, status=1)["diagnostics"][0]
    if (issue["code"], issue["path"], issue["function"]) != ("V302", "checkout.ml", "pay"):
        raise ValueError(f"expected the failure at the checkout, got {issue}")
    issue, = p.vox("diagnose", "--module", "checkout.ml", "--run", status=1)["diagnostics"]
    data = issue["data"]
    if data.get("nativePredicate") not in (None, dict(name="Checkout.covered", value=False)):
        raise ValueError("wrong native witness")
    changed = p.vox("check", "cart.ml", "-j", p.jobs, "--review", digest, status=1)["diagnostics"][0]
    if (changed["code"], changed["path"]) != ("V306", "price.ml"):
        raise ValueError("a review must point at the changed price rule")
    p.write("price.ml", source)
    again = p.vox("check", ".", "-j", p.jobs, "--review", digest)
    if any(not check["reused"] for check in again["checks"]):
        raise ValueError("expected the original project")
    print("Two modules accepted higher prices. The checkout refused them.", flush=True)


def forged(p, result):
    """Pair a caller with a library that proved some other interface."""
    checks = reports(result)
    root = Path(checks["price.ml"]["evidence"]["directory"])
    for name in ("Interface/Of_Price.antt", "Lib.antt", "result.json"):
        file = root / name
        original = file.read_bytes()
        if name == "result.json":
            data = json.loads(original)
            data["offers"]["Price"] = "0" * 64
            file.write_text(json.dumps(data))
        else:
            file.write_bytes(original + b" ")
        p.vox("verify", "--project", ".", status=1)
        file.write_bytes(original)
    p.vox("verify", "--project", ".")


def mixer(p):
    """A worker and generic functions rely on the rules of an array library."""
    folder = p.root / "mixer"
    shutil.copytree(HERE / "tests/mixer", folder)
    q = Project(folder, p.jobs)
    checks = reports(q.vox("check", ".", "-j", p.jobs))
    evidence = checks["mixer.ml"]["evidence"]
    expected = dict(mix=["Levels.level"], on=["Levels.item"], some=["Levels.item"],
                    size=["Levels.count"], quiet=["Levels.level"])
    if evidence["assumes"] != expected or evidence["axioms"]:
        raise ValueError(f"different rules {evidence['assumes']}")
    levels = folder / "levels.ml"
    levels.write_text(levels.read_text().replace("n / 2", "100 - (if n > 100 then 0 else 100 - n)"))
    project = q.vox("check", ".", "-j", p.jobs)["project"]
    if project["recompiled"] != ["mixer.ml"]:
        raise ValueError("removing a division changed the proof above it")
    levels.write_text((HERE / "tests/mixer/levels.ml").read_text())
    project = q.vox("check", ".", "-j", p.jobs)["project"]
    q.run_plain(Path(project["directory"]), ("levels", "mixer"), [("native", "4096 samples mixed\n")], project=True)
    print("A parallel worker and three generic calls kept their proof.", flush=True)


def layout(p):
    saved = (HERE / "vox.project.json").read_text()
    for old, new, reason in [
            ('"price.ml",\n    {', '{"file": "price.ml", "using": ["checkout.ml"]},\n    {', "price.ml uses checkout.ml"),
            ('["price.ml", "cart.ml"]', '["cart.ml"]', "price.ml")]:
        p.write("vox.project.json", saved.replace(old, new, 1))
        failure = p.vox("check", ".", "-j", p.jobs, status=1)
        failure = failure.get("diagnostics", [failure])[0]
        text = failure.get("error", "") + failure.get("message", "")
        if failure["code"] != "V301" or reason not in text:
            raise ValueError(f"expected {reason}, got {failure}")
    p.write("vox.project.json", saved)
    print("Reported a cycle and a library missing from the project file.", flush=True)


def check(p):
    for name in (*FILES, *(file + "i" for file in FILES), "main.ml", "tests/native.ml", "vox.project.json"):
        shutil.copyfile(HERE / name, p.root / Path(name).name)
    result, digest = proved(p)
    forged(p, result)
    private_edit(p, digest)
    mistake(p, digest)
    layout(p)
    mixer(p)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-checkout-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
