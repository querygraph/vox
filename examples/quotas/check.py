"""Use checked arithmetic to publish new immutable quota records."""
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from parallel.check import compare, prove, run
from pools.check import POOL
from programs.check import Project

SOURCE = (HERE / "quota.ml").read_text()
CLAIMS = ["Code.safe_empty", "Code.safe_open_slot", "Code.safe_correct",
          "Code.contract_reserve", "Code.safe_first", "Code.check_valid",
          "Code.safe_batch", "Code.check_audit", "law_reserve"]


def replay(p, name, kind):
    failure = p.reject(name, kind, "V110")
    issue, = p.vox("diagnose", name + ".ml", "--run", status=1)["diagnostics"]
    d = issue["data"]
    if (issue["code"] != "V110" or d["inputs"] != failure["inputs"]
            or d["fault"]["kind"] != kind or d["native"] != d["observed"]):
        raise ValueError("the native and modeled results must agree")
    print(d["message"], flush=True)
    return d


def faults(p):
    p.write("quota.ml", SOURCE.replace("not q.paused && ", ""))
    problem = p.reject("quota", "paused", "V302")
    if problem["path"] != "quota.antt":
        raise ValueError("only the law should catch the missing pause")
    p.write("quota.ml", SOURCE.replace("{ q with used = q.used + 1 }", "q"))
    wrong = replay(p, "quota", "postcondition")
    if (wrong["native"]["value"] != wrong["inputs"][0]
            or wrong["nativePredicate"] != dict(name="correct", value=False)):
        raise ValueError("missing native violation of the postcondition")
    p.write("quota.ml", SOURCE)
    p.write("wrong.ml", SOURCE.splitlines()[0] + """
let extra q = if q.used <= q.limit then { q with used = q.used + 1 } else q
""")
    overflow = replay(p, "wrong", "overflow")
    before, = overflow["inputs"]
    after = overflow["native"]["value"]["fields"]
    if (before["fields"]["limit"] != overflow["fault"]["left"]
            or after["used"] != overflow["fault"]["wrapped"]
            or after["paused"] != before["fields"]["paused"]
            or after["limit"] != before["fields"]["limit"]):
        raise ValueError("missing native overflow inside a record")


def evidence(p):
    result = prove(p, "quota", CLAIMS, kind="vox-mixed-1", scheduler=POOL)
    if result["parallel"]["calls"]["batch"]["lengthParameter"] != 3:
        raise ValueError("unexpected native position of the batch input")
    p.edits("quota", "quota", ["quota.antt", "quota.mli", "quota/Code.antt",
                               "quota/Code/Parallel.antt", "quota/quota.cmt", "quota/quota.o"])
    report = p.vox("check", "quota.ml", "-j", p.jobs)
    unit, = report["files"]
    row = next(x for x in unit["functions"] if x["name"] == "reserve")
    if [item["kind"] for item in row["claims"]] != ["contract", "law"]:
        raise ValueError("missing law or contract for reserve")


def check(p):
    for name in ("quota.ml", "quota.mli", "quota.antt", "main.ml", "tests/native.ml"):
        shutil.copyfile(HERE / name, p.root / Path(name).name)
    faults(p)
    evidence(p)
    compare(p, "quota", ("quota",))
    run(p, "quota", ("quota",), "main", "0/-1\n0/0\n1/1\n1/3\n")
    expected = "162 quotas, 9 openings and 48 batch settings passed"
    run(p, "quota", ("quota",), "native", expected + "\n")
    print(expected, "at 1, 2, 4 and 8.", flush=True)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-quotas-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
