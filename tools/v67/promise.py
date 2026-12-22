"""Check vox/promise.in on callers of an abstract library function.

A caller may call twice and rely on getting the same answer. It may
not rely on a result that the promise leaves open.

  python3 tools/v67/promise.py LOGDIR
"""
from pathlib import Path
import sys
import tempfile

VOX = Path(__file__).resolve().parents[2] / "vox"
sys.path.insert(0, str(VOX))
import replay

SUPPORT = ("Machine", "Contract", "Checked", "Promise")
CALLERS = """use vox.Code.Promise
from std.Int use ℤ, pos
from std.Bool use Bool, true
from std.Path use ◌≡◌, refl

abbrev Rule : (ℤ → ℤ → Checked.Program ℤ) → Type 1
Rule f = (lo x : ℤ) → Promise.Kept (Machine.value true) (λ _. Unit {0}) (λ r. Machine.value true) (f lo x).0

abbrev pub g : (ℤ → ℤ → Checked.Program ℤ) → ℤ → ℤ → Machine.Calc ℤ
g given₀f lo x = Machine.bind (Machine.value x) (λ a. (given₀f lo a).0)

abbrev pub twice : (ℤ → ℤ → Checked.Program ℤ) → ℤ → ℤ → Machine.Calc (ℤ × ℤ)
twice given₀f lo x = Machine.bind ((given₀f lo x).0) (λ a. Machine.bind ((given₀f lo x).0) (λ b. Machine.value (a, b)))

pub safe_g : (given₀f : ℤ → ℤ → Checked.Program ℤ) → Rule given₀f → (lo p : ℤ) → g given₀f lo p (λ _. Unit {0})
safe_g given₀f kept₀f lo p =
  let c = kept₀f lo p refl in c.1.1.1 _ (c.1.1.0 _ tt)

pub same_twice : (given₀f : ℤ → ℤ → Checked.Program ℤ) → Rule given₀f → (lo p : ℤ) → twice given₀f lo p (λ r. r.0 ≡ r.1)
same_twice given₀f kept₀f lo p =
  let c = kept₀f lo p refl in let q = c.0 in
  c.1.1.1 _ (c.1.1.0 _ (c.1.1.1 _ (c.1.1.0 _ refl)))
"""
WRONG = """
pub is_zero : (given₀f : ℤ → ℤ → Checked.Program ℤ) → Rule given₀f → (lo p : ℤ) → g given₀f lo p (λ r. r ≡ p)
is_zero given₀f kept₀f lo p =
  let c = kept₀f lo p refl in c.1.1.1 _ (c.1.1.0 _ refl)
"""


def run(logs, label, extra, claims):
    code = "".join(f"pub mod {name}\n" for name in SUPPORT) + CALLERS + extra
    files = {"Lib.antt": b"pub mod Code\n", "Code.antt": code.encode()}
    for name in SUPPORT:
        files[f"Code/{name}.antt"] = (VOX / (name.lower() + ".in")).read_bytes()
    folder = Path(tempfile.mkdtemp(prefix=label + "-", dir=logs))
    try:
        output, _ = replay.kernel_run(folder, files["Lib.antt"], 4, claims, {}, modules=files)
    except RuntimeError:
        return False, (folder / "log").read_text()
    return True, output


def main():
    logs = Path(sys.argv[1])
    logs.mkdir(parents=True, exist_ok=True)
    claims = ["Code.Promise.keep", "Code.safe_g", "Code.same_twice"]
    accepted, output = run(logs, "accepted", "", claims)
    if not accepted or output.count("axioms: none") != len(claims):
        sys.exit("expected both kernels to accept the callers\n" + output)
    print("Accepted", ", ".join(claims))
    accepted, output = run(logs, "refused", WRONG, [*claims, "Code.is_zero"])
    if accepted or "TypeMismatch: in `is_zero`" not in output:
        sys.exit("expected a type mismatch in is_zero\n" + output)
    print("Refused a result the promise leaves open")


if __name__ == "__main__":
    main()
