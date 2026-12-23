"""Keep a public shipping rule across builds and across a module boundary."""
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from programs.check import Project


QUOTE = "Rate.quote requires valid ensures standard"
EXPECT = ("--expect", QUOTE, "--expect", "Cart.handles check")
NOBODY = dict(direct=[], indirect=[])
RATE = dict(function="Rate.quote", promise="requires valid ensures standard", occurrences=1)
BOTH = [dict(RATE, callers=dict(direct=["Cart.handles", "Cart.postage"], indirect=[])),
        dict(function="Cart.handles", promise="check", occurrences=1, callers=NOBODY)]


def missing(p, args, expectation, actual):
    result = p.vox("check", *args, "-j", p.jobs, "--expect", expectation, status=1)
    issue, = result["diagnostics"]
    name, wanted = expectation.split(" ", 1)
    if (result["proof"] or issue["code"] != "V305" or issue["function"] != name
            or issue["expected"] != wanted or issue["actual"] != actual):
        raise ValueError(f"unexpected diagnostic {issue}")


def verified(p):
    args = ("check", ".", "-j", p.jobs, *EXPECT)
    report = p.vox(*args)
    checks = report["checks"]
    if (report["expectations"] != BOTH or len(checks) != 2
            or any(r["reused"] or r["evidence"]["axioms"]
                   or r["evidence"]["kernels"] != ["new", "proved"] for r in checks)):
        raise ValueError("expected fresh proofs in both contexts")
    summary = p.vox(*args, "--summary")
    if (summary["expectations"] != BOTH or summary["counts"]["direct"] != 5
            or not all(t["reused"] for t in summary["targets"])):
        raise ValueError("expected two reused proofs")
    one = p.vox("check", "rate.ml", "--expect", QUOTE, "-j", p.jobs)
    pair = p.vox("check", "cart.ml", "--using", "rate.ml", *EXPECT, "-j", p.jobs)
    if (one["expectations"] != [dict(RATE, callers=NOBODY)] or pair["expectations"] != BOTH
            or not one["reused"] or not pair["reused"]):
        raise ValueError("an expectation should leave the proof key unchanged")
    missing(p, ["."], "Rate.quote ensures standard", "requires valid ensures standard")
    missing(p, [".", "--summary"], "Rate.quote requires positive ensures standard",
            "requires valid ensures standard")
    missing(p, ["rate.ml"], "Cart.handles check", "missing unit")
    missing(p, ["."], "Cart.postage check", "no direct result proof")
    p.run_plain(Path(report["project"]["directory"]), ("rate", "cart"),
                [("main", "invalid subtotal\n499 cents\n0 cents\n0 cents\n"),
                 ("native", "18434 postage checks passed\n")], project=True)


def regression(p):
    spec = (HERE / "rate.mli").read_text()
    body = (HERE / "rate.ml").read_text()
    p.write("rate.mli", spec.replace("  [@@vox.ensures standard]\n", ""))
    p.write("rate.ml", body.replace("subtotal < 5000", "subtotal <= 5000"))
    missing(p, ["."], QUOTE, "no public result rule")
    ordinary = p.vox("check", ".", "--summary", "-j", p.jobs)
    if ordinary["counts"]["direct"] != 5 or not all(t["reused"] for t in ordinary["targets"]):
        raise ValueError("proof coverage alone cannot detect this regression")
    missing(p, ["cart.ml", "--using", "rate.ml"], QUOTE, "no public result rule")
    p.write("rate.mli", spec)
    issue, = p.vox("check", "rate.ml", "-j", p.jobs, "--expect", QUOTE, status=1)["diagnostics"]
    if (issue["code"] != "V110" or issue["inputs"] != [5000] or issue["observed"]["value"] != 499):
        raise ValueError("expected the shipping fee at the free threshold")
    p.write("rate.ml", body.replace("subtotal < 5000 then 499 else 0",
                                   "subtotal >= 5000 then 0 else 499"))
    fixed = p.vox("check", ".", "--summary", "-j", p.jobs, *EXPECT)
    if fixed["expectations"] != BOTH or any(t["reused"] for t in fixed["targets"]):
        raise ValueError("expected fresh evidence for both changed targets")
    print("Caught a missing rule and a wrong fee. Verified the repair.", flush=True)


def check(p):
    for name in ("rate.ml", "rate.mli", "cart.ml", "main.ml", "tests/native.ml", "vox.project.json"):
        shutil.copyfile(HERE / name, p.root / Path(name).name)
    verified(p)
    regression(p)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-postage-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
