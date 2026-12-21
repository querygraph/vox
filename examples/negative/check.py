"""Compare the imperative loop, the map and the worker with a shared input."""
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from arithmetic.check import scalar
from parallel.check import compare, prove, run
from pools.check import POOL
from programs.check import Project

SOURCE = (HERE / "negative.ml").read_text()
DIRECT = SOURCE.split("\nlet batch ")[0]
CLAIMS = ["Code.safe_inverted", "Code.contract_original", "Code.contract_direct", "Code.contract_batch"]


def standalone(p):
    p.write("plain.ml", DIRECT)
    result = scalar(p, "plain", CLAIMS[:-1],
                    ("Machine", "Checked", "Direct", "Interval", "Fill", "Reference",
                     "Contract", "Digits", "Linear"))
    if "parallel" in result or any(name.startswith("aurox") for name in result["native"]):
        raise ValueError("map pulled in the parallel runtime")
    p.write("standalone.ml", """let () =
  let xs = [: min_int; 0; 1; 128; 255; max_int :] in
  let expected = [: 255; 255; 254; 127; 0; 0 :] in
  if Plain.direct xs <> expected || Plain.original xs <> expected then failwith "direct";
  print_endline "same negative"
""")
    p.run_plain(p.root / "plain", ("plain",), [("standalone", "same negative\n")])
    p.edits("plain", "plain", ["plain/Code/Reference.antt", "plain/Code/Fill.antt", "plain/Code/Direct.antt"])

    wrong = DIRECT.replace("Iarray.map (fun x -> 255 - min 255 (max 0 x))",
                           """Iarray.mapi (fun i x ->
    let y = 255 - min 255 (max 0 x) in
    if i = 1 then min 254 y else y)""")
    p.write("wrong.ml", wrong)
    d = p.replay("wrong", "difference", out="almost")
    fault = dict(position=1, reference=255, worker=254)
    if (d["firstDifference"] != fault or d["nativeReference"] != dict(name="original", value=255)
            or d["native"] != dict(value=254) or d["inputs"][0]["length"] != 2):
        raise ValueError("expected a gray pixel in place of white at position one")
    skip, = p.vox("diagnose", "wrong.ml", "--run", "--max-elements", "7",
                  status=1)["diagnostics"]
    if skip["data"].get("skipped") != dict(elements=8, limit=7):
        raise ValueError("missing the copy or one of the two results in the replay budget")


def hand(p):
    p.write("flags.ml", """let original (xs : int iarray) = Iarray.map (fun _ -> true) xs
let fresh (xs : int iarray) = Iarray.init (Iarray.length xs) (fun _ -> true)
[@@vox.same_as original]
""")
    template = p.vox("model", "flags.ml", "--goal", "fresh")["template"]
    p.write("flags.antt", template)
    p.reject("flags", "unfinished", "V302")
    proof = template.replace("λ i live. ?", "λ i live. (tt, (live, λ _. refl))")
    p.write("flags.antt", "from std.Path use refl\n\n" + proof)
    scalar(p, "flags", ["Code.safe_original", "proof_fresh"],
           ("Machine", "Checked", "Direct", "Reference", "Contract"))
    body = (p.root / "flags.ml").read_text()
    p.write("flags.ml", body.replace("-> true", "-> false", 1))
    p.reject("flags", "changed", "V302")


def check(p):
    for f in ("negative.ml", "negative.mli", "main.ml", "tests/native.ml"):
        shutil.copyfile(HERE / f, p.root / Path(f).name)
    result = prove(p, "negative", CLAIMS, scheduler=POOL)
    for name, theorem in [("original", "Fill.Verified"), ("direct", "Reference.Equivalent"),
                          ("batch", "Reference.AllSettings")]:
        claim = result["statements"]["Code.contract_" + name]
        if f'"vox.Code.{theorem}"' not in claim or '"vox.Code.original"' not in claim:
            raise ValueError("wrong replacement " + name)
    p.edits("negative", "negative", ["negative.ml", "negative.mli", "negative/Code/Reference.antt",
                                     "negative/Code/Parallel.antt", "negative/negative.o", "negative/result.json"])
    compare(p, "negative", ("negative",))
    run(p, "negative", ("negative",), "main", "255 255 254 127 0 0\n")
    run(p, "negative", ("negative",), "native", "192 replacements passed\n")
    print("192 pooled replacements at each of 1, 2, 4 and 8 domains.", flush=True)
    standalone(p)
    hand(p)
    p.write("negative.mli", (HERE / "negative.mli").read_text().replace("[@@vox.same_as original]", "", 1))
    p.reject("negative", "missing", "V301")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-negative-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
