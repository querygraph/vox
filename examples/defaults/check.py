"""Check strict defaults, checked extraction and the value at each position."""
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

SOURCE = (HERE / "config.ml").read_text()
CLAIMS = ["Code.safe_present", "Code.contract_extract", "Code.safe_chosen",
          "Code.contract_read", "Code.contract_choose", "Code.safe_expected",
          "Code.contract_fill", "Code.contract_select"]


def faults(p):
    def replay(source, kind, folder):
        p.write("mistake.ml", source + "\n")
        return p.replay("mistake", kind, out=folder)

    invalid = dict(exception="Invalid_argument")
    bounds = replay("let load defaults = Option.value (Some 7) ~default:(Iarray.get defaults 0)",
                    "bounds", "empty")
    if bounds["inputs"][0]["length"] != 0 or bounds["native"] != invalid:
        raise ValueError("the default must be evaluated with a present value")
    overflow = replay("let load n = Option.value ~default:(n + 1) (Some 7)", "overflow", "wrap")
    if overflow["inputs"] != [overflow["target"]["maximum"]] or overflow["native"] != dict(value=7):
        raise ValueError("the final value must not hide a wrapped argument")
    p.write("lazy_default.ml", """let load defaults =
  match Some 7 with
  | Some v -> v
  | None -> Iarray.get defaults 0
let known (x : int option) =
  if Option.is_some x then Option.get x else 0
""")
    scalar(p, "lazy_default", ["Code.safe_load", "Code.safe_known"],
           ("Machine", "Choice", "Contract", "Digits", "Linear"))
    p.write("empty_input.ml", """let () =
  Printf.printf "%d %d %d\\n" (Lazy_default.load [: :])
    (Lazy_default.known None) (Lazy_default.known (Some 1))
""")
    p.run_plain(p.root / "lazy_default", ("lazy_default",), [("empty_input", "7 0 1\n")])

    wrong = replay("""let load (x : int option) (y : int option) =
  if Option.is_some x then Option.get y else 0""", "option_get", "different")
    if [v["tag"] for v in wrong["inputs"]] != ["Some", "None"] or wrong["native"] != invalid:
        raise ValueError("the presence test must guard the same input")
    p.write("config.ml", SOURCE.replace("if Option.is_none", "if Option.is_some"))
    call = p.replay("config", "precondition", out="reversed")
    if (call["nativePredicate"] != dict(name="present", value=False)
            or call["inputs"][1] != dict(tag="None") or call["native"] != invalid):
        raise ValueError("the call must require a present value")
    p.write("config.ml", SOURCE.replace("Option.value ~default:fallback", "Option.get"))
    missing = p.replay("config", "option_get", out="unguarded")
    if missing["function"] != "fill" or missing["firstFailure"] != 0 or missing["native"] != invalid:
        raise ValueError("a worker's Option.get must be guarded")
    p.write("config.ml", SOURCE.replace("Option.value ~default:fallback", "Option.value ~default:0"))
    bug = p.replay("config", "postcondition", out="fallback")
    if (bug["inputs"][0] == 0 or bug["native"] != dict(value=0)
            or bug["nativePredicate"] != dict(name="expected", value=False)):
        raise ValueError("the worker must use the supplied fallback")
    p.write("config.ml", SOURCE)


def check(p):
    for name in ("config.ml", "config.mli", "main.ml", "tests/native.ml"):
        shutil.copyfile(HERE / name, p.root / Path(name).name)
    faults(p)
    result = prove(p, "config", CLAIMS, scheduler=POOL)
    goals = result["statements"]
    left, right = (goals["Code.contract_" + name] for name in ("fill", "select"))
    if (left.replace('"vox.Code.fill"', '"vox.Code.select"') != right
            or not right.endswith('("vox.Code.expected" lo₀ hi₀ p₀ p₁ i₀)) "Prim.⊥")')):
        raise ValueError("the two workers must promise the same result at each position")
    p.edits("config", "config", ["config.ml", "config.mli", "config/Code.antt",
                                 "config/Code/Choice.antt", "config/Code/Contract.antt",
                                 "config/Code/Checked.antt", "config/config.cmt", "config/config.o"])
    compare(p, "config", ("config",))
    run(p, "config", ("config",), "main", "10 42 0 10\n10 42 0 10\n")
    expected = "30 scalar cases, 300 pairs of batches passed"
    run(p, "config", ("config",), "native", expected + "\n")
    print(expected, "at 1, 2, 4 and 8.", flush=True)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="vox-defaults-") as tmp:
        check(Project(Path(tmp), sys.argv[1]))
