"""Check three standard traversals and the same per-position promise on a pool."""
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

SOURCE = (HERE / "window.ml").read_text()
DIRECT = SOURCE.split("\nlet together ")[0]
CLAIMS = ["Code.safe_keep_count", "Code.safe_clean", "Code.safe_nonnegative",
          "Code.contract_clamp", "Code.safe_kept", "Code.contract_recent", "Code.contract_positions"]
ORDER = {"clamp": "Iarray.map", "recent": "Iarray.mapi", "positions": "Iarray.init"}


def faults(p):
    def replay(text, kind, folder):
        p.write("mistake.ml", text + "\n")
        return p.replay("mistake", kind, out=folder)

    zero = dict(value=0)
    less = replay(DIRECT.replace("i < Iarray.length xs - n", "i <= Iarray.length xs - n", 1),
                  "postcondition", "off-by-one")
    if (less["inputs"] != [1, dict(length=1, default=0, cells=[dict(index=0, value=1)])]
            or less["native"] != zero or less["nativePredicate"] != dict(name="kept", value=False)):
        raise ValueError("expected one retained reading")
    negative = replay(DIRECT.replace("[@@vox.requires keep_count]", "", 1), "overflow", "negative")
    if (int(negative["inputs"][0]) != -int(negative["target"]["maximum"])
            or negative["inputs"][1] != dict(length=1, default=0, cells=[])
            or negative["native"] != zero or negative["fault"]["wrapped"] != negative["target"]["minimum"]):
        raise ValueError("the overflow must replay with a one-element input")
    clamp = replay(DIRECT.replace("max 0 x", "min 0 x"), "postcondition", "floor")
    if clamp["nativePredicate"] != dict(name="nonnegative", value=False):
        raise ValueError("missed the wrong clamp")
    past = replay("let f (xs : int iarray) = Iarray.init (Iarray.length xs) "
                  "(fun i -> Iarray.get xs (i + 1))", "bounds", "past")
    if past["native"] != dict(exception="Invalid_argument") or past["firstFailure"] != 0:
        raise ValueError("missed the wrong index")


def plain(p):
    p.write("plain.ml", DIRECT)
    result = scalar(p, "plain", CLAIMS, ("Machine", "Checked", "Direct", "Contract", "Digits", "Linear"))
    if "parallel" in result or any(name.startswith("aurox") for name in result["native"]):
        raise ValueError("a direct caller must stand alone")
    calls = result["traversals"]["calls"]
    if {k: v["operation"] for k, v in calls.items()} != ORDER:
        raise ValueError("wrong standard operation")
    p.write("direct_call.ml", """let () =
  let xs = [: -6; 11; 35; -9; 8 :] in
  let result = Plain.recent 3 xs in
  if result <> Plain.positions 3 xs then failwith "different";
  Iarray.to_list result |> List.map string_of_int |> String.concat " " |> print_endline
""")
    p.run_plain(p.root / "plain", ("plain",), [("direct_call", "0 0 35 0 8\n")])
    p.edits("plain", "plain", ["plain.ml", "plain/Code/Direct.antt", "plain/plain.o", "plain/result.json"])
    return result


def handwritten(p):
    p.write("truth.ml", "let all (a : int iarray) = Iarray.map (fun _ -> true) a [@@vox.check]\n")
    goal = p.vox("model", "truth.ml", "--goal", "all")
    p.write("truth.antt", goal["template"])
    p.reject("truth", "unfinished", "V302")
    p.write("truth.antt", "from std.Path use refl\n\n" + goal["template"].replace("?", "(live, λ _. refl)"))
    scalar(p, "truth", ["proof_all"], ("Machine", "Checked", "Direct"))


def provider(p):
    p.write("floor.ml", "let clean x = max 0 x\n")
    p.write("floor.mli", "val clean : int -> int\n")
    p.write("linked.ml", "let clip xs = Iarray.map Floor.clean xs\n")
    args = ("linked.ml", "--using", "floor.ml")
    result = p.vox("prove", *args, "--out", "linked", "-j", p.jobs)
    if (result["format"] != "vox-machine-graph-1" or "parallel" in result
            or result["claims"] != ["Code.safe_clip"] or result["proved"] != ["Floor"]
            or result["axioms"] or result["kernels"] != ["new", "proved"]
            or result != p.vox("verify", "--module", *args, "linked")):
        raise ValueError("different direct mapping or provider")
    p.write("use_link.ml", """let () =
  let xs = Linked.clip [: min_int; max_int :] in
  if xs <> [: 0; max_int :] then failwith "bounds";
  print_endline "imported map"
""")
    p.run_plain(p.root / "linked", ("floor", "linked"), [("use_link", "imported map\n")])


def check(p):
    for name in ("window.ml", "window.mli", "main.ml", "tests/native.ml"):
        shutil.copyfile(HERE / name, p.root / Path(name).name)
    handwritten(p)
    provider(p)
    first = plain(p)
    faults(p)
    result = prove(p, "window", CLAIMS + ["Code.contract_together"], scheduler=POOL)
    if result["traversals"] != first["traversals"] or set(result["parallel"]["calls"]) != {"together"}:
        raise ValueError("different direct calls after adding workers")
    if any(first["statements"][c] != result["statements"][c] for c in CLAIMS):
        raise ValueError("different direct promises after adding workers")
    expected = '("vox.Code.kept" lo₀ hi₀ p₀ p₁ i₀)'
    for name in ("recent", "positions", "together"):
        claim = result["statements"]["Code.contract_" + name]
        if expected not in claim or '"vox.Code.keep_count"' not in claim:
            raise ValueError("missing position or count in " + name)
    p.edits("window", "window", ["window.mli", "window/Code.antt", "window/Code/Parallel.antt",
                                 "window/Code/Direct.antt", "window/window.cmt"])
    compare(p, "window", ("window",))
    run(p, "window", ("window",), "main", "0 11 35 0 8\n" + "0 0 35 0 8\n" * 3)
    expected = "72 direct pairs and 1152 pooled windows passed"
    run(p, "window", ("window",), "native", expected + "\n")
    print(expected, "at 1, 2, 4 and 8.", flush=True)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-window-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
