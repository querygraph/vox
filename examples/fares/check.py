"""Insist on the reviewed price when both the rule and implementation can change."""
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from programs.check import Project


TARGET = "Fare.ticket"
EXPECT = ("--expect", "Fare.ticket requires valid ensures correct")


def review(p):
    whole = p.vox("check", ".", "-j", p.jobs, *EXPECT, "--review", TARGET, "--review", "Gate.allowed")
    rule, caller = whole["reviews"]
    terms = rule["contract"]
    if (rule["matched"] or rule["occurrences"] != 1
            or rule["callers"] != dict(direct=["Gate.allowed", "Gate.buy"], indirect=[]) or terms["promise"] != EXPECT[1].split(" ", 1)[1]
            or sorted(terms["definitions"]) != ["Fare.adult", "Fare.correct", "Fare.standard", "Fare.valid"]):
        raise ValueError("unexpected fare terms")
    if (caller["occurrences"] != 1 or sorted(caller["contract"]["definitions"])
            != ["Fare.ticket", "Fare.valid", "Gate.allowed", "Gate.buy"]):
        raise ValueError("missing imported definitions")
    p.run_plain(Path(whole["project"]["directory"]), ("fare", "gate"),
                [("main", "invalid age\n0 cents\n250 cents\n100 cents\n"), ("native", "11003 fares checked\n")],
                project=True)
    request = TARGET + "=" + rule["digest"]
    again = p.vox("check", ".", "--summary", "-j", p.jobs, "--review", request)
    if not all(row["reused"] for row in again["targets"]) or again["reviews"] != [dict(rule, matched=True)]:
        raise ValueError("a review should leave the proof key unchanged")
    for args in (("fare.ml",), ("fare.ml", "--only", "ticket"), ("gate.ml", "--using", "fare.ml")):
        result = p.vox("check", *args, "-j", p.jobs, "--review", request)
        callers = rule["callers"] if args[0] == "gate.ml" else dict(direct=[], indirect=[])
        if result["reviews"] != [dict(rule, matched=True, callers=callers)]:
            raise ValueError("expected the same promise in a different context")
    return request


def revisions(p, request):
    source = (HERE / "fare.ml").read_text()
    amount = "then 250 else 100"
    shifted = "(* The thresholds stay in the contract. *)\nlet other n = n\n\n" + source
    alternative = source.replace("if age < 12 then 0 else if age < 65 then 250 else 100",
                                 "if age >= 65 then 100 else if age < 12 then 0 else 250")
    for edit in (shifted, alternative):
        p.write("fare.ml", edit)
        value = p.vox("check", "fare.ml", "-j", p.jobs, "--review", request)
        if value["reused"] or not value["reviews"][0]["matched"]:
            raise ValueError("wanted a new proof of the same result")
    weak = source.replace("amount = 250", "amount <= 250").replace(amount, "then 0 else 100")
    always = source.replace("let correct age price =\n  if age < 12 then price = 0 else adult age price",
                            "let correct (_ : int) (_ : int) = true")
    for edit in (weak, always, source.replace("0 <= age", "0 < age")):
        if edit == source:
            raise ValueError("missing edit")
        p.write("fare.ml", edit)
        for _ in range(2):
            result = p.vox("check", "fare.ml", "--summary", "-j", p.jobs, *EXPECT,
                           "--review", request, status=1)
            failure, = result["diagnostics"]
            if (failure["code"] != "V306" or failure["expected"] != request.split("=")[1]
                    or failure["actual"] == failure["expected"]):
                raise ValueError("expected a contract change on both fresh and reused proofs")
        accepted = p.vox("check", "fare.ml", "-j", p.jobs, *EXPECT, "--review", TARGET)
        if not accepted["reused"] or accepted["reviews"][0]["digest"] != failure["actual"]:
            raise ValueError("expected the changed predicate even though its name survived")
    p.write("fare.ml", source.replace(amount, "then 0 else 100"))
    failure, = p.vox("check", "fare.ml", "-j", p.jobs, "--review", request, status=1)["diagnostics"]
    if failure["code"] != "V110" or not 12 <= failure["inputs"][0] < 65:
        raise ValueError("a wrong answer must still report the counterexample")
    p.write("fare.ml", source)
    final = p.vox("check", ".", "--summary", "-j", p.jobs, "--review", request)
    if not final["reviews"][0]["matched"]:
        raise ValueError("missing restored contract")
    print("Reviewed both sides of the purchase and caught three rule changes.", flush=True)


def check(p):
    for name in ("fare.ml", "fare.mli", "gate.ml", "main.ml", "tests/native.ml", "vox.project.json"):
        shutil.copyfile(HERE / name, p.root / Path(name).name)
    revisions(p, review(p))


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-fares-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
