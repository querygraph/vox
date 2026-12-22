"""The V67 prototype, written by hand. Remove it once Vox generates these files.

Each caller is quantified over any function that meets a library's
interface. Run from the root with the usual ANTT settings and give
a directory for the logs.
"""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import sys
import tempfile
import time

V = Path("vox").resolve()
sys.path.insert(0, str(V))
import replay

HEAD="""from std.Bool use Bool, false, true
from std.Int use ℤ, pos, suc_ℤ, pred_ℤ
from std.Nat use zero
from std.Path use ◌≡◌, refl
use vox.Code.Machine
use vox.Code.Contract
from vox.Code.Machine use Le, Calc, Fits
"""
def interface(correct):
    return HEAD+"""
abbrev pub valid : ℤ → ℤ → ℤ → Calc Bool
valid lo hi x = Machine.atMost (Machine.value (pos zero)) (Machine.value x)

abbrev pub correct : ℤ → ℤ → ℤ → ℤ → Calc Bool
correct lo hi x r = %s

abbrev pub Meets : (ℤ → ℤ → ℤ → Calc ℤ) → Type 1
Meets f = (lo hi : ℤ) → Le lo (pred_ℤ (pos zero)) → Le (suc_ℤ (pos zero)) hi →
  (p : ℤ) → Le lo p → Le p hi → (k : ℤ → Type 0) →
  Contract.given (valid lo hi p)
    (((r : ℤ) → Fits lo hi r → correct lo hi p r (λ ok. ok ≡ true) → k r) → f lo hi p k)
""" % correct
STRONG="Machine.atMost (Machine.value (pos zero)) (Machine.value r)"
WEAK="Machine.value true"
RATE=HEAD+"""use vox.RateApi

abbrev pub price : ℤ → ℤ → ℤ → Calc ℤ
price lo hi x = Machine.choose (Machine.atMost (Machine.value x) (Machine.value (pos zero)))
  (Machine.value (pos zero)) (Machine.value x)

pub meets : RateApi.Meets price
meets lo hi h2 h3 p h5 h6 k =
  ((λ v done. ((λ a. done (pos zero) (Machine.before h2 (Machine.back (pos zero)), Machine.before (Machine.step (pos zero)) h3)
      ((λ _. refl), (λ c. Machine.impossible c))),
    (λ b. done p (h5, h6) ((λ _. refl), (λ c. Machine.impossible (Machine.before c v)))))), (λ _. tt))
"""
RATE2=RATE.replace("(Machine.value (pos zero)) (Machine.value x)\n","(Machine.value x) (Machine.value x)\n",1).replace("""done (pos zero) (Machine.before h2 (Machine.back (pos zero)), Machine.before (Machine.step (pos zero)) h3)
      ((λ _. refl), (λ c. Machine.impossible c))""","done p (h5, h6) ((λ _. refl), (λ c. Machine.impossible (Machine.before c v)))")
QUOTE=HEAD+"""use vox.RateApi
use vox.QuoteApi

abbrev pub quote : (ℤ → ℤ → ℤ → Calc ℤ) → ℤ → ℤ → ℤ → Calc ℤ
quote price lo hi x = Machine.bind (Contract.require (RateApi.valid lo hi x) (price lo hi x))
  (λ a. Contract.require (RateApi.valid lo hi a) (price lo hi a))

pub meets : (price : ℤ → ℤ → ℤ → Calc ℤ) → RateApi.Meets price → QuoteApi.Meets (quote price)
meets price rate lo hi h2 h3 p h5 h6 k =
  ((λ v done. ((λ q. (refl, (rate lo hi h2 h3 p h5 h6
      (λ a. Contract.require (RateApi.valid lo hi a) (price lo hi a) k)).0 v
      (λ r f c. ((λ w. (refl, (rate lo hi h2 h3 r f.0 f.1 k).0 w done)),
        (λ w. Machine.conflict refl (c.1 w)))))),
    (λ q. Machine.impossible (Machine.before q v)))), (λ _. tt))
"""
CHECKOUT=HEAD+"""use vox.QuoteApi

abbrev pub checkout : (ℤ → ℤ → ℤ → Calc ℤ) → ℤ → ℤ → ℤ → Calc ℤ
checkout quote lo hi x = Machine.choose (QuoteApi.valid lo hi x)
  (Contract.require (QuoteApi.valid lo hi x) (quote lo hi x)) (Machine.value (pos zero))

pub charged : (quote : ℤ → ℤ → ℤ → Calc ℤ) → QuoteApi.Meets quote →
  (lo hi : ℤ) → Le lo (pred_ℤ (pos zero)) → Le (suc_ℤ (pos zero)) hi → (p : ℤ) → Le lo p → Le p hi →
  Machine.atMost (Machine.value (pos zero)) (checkout quote lo hi p) (λ b. b ≡ true)
charged quote q lo hi h2 h3 p h5 h6 =
  ((λ v. ((λ v2. (refl, (q lo hi h2 h3 p h5 h6
       (λ y. (Le (pos zero) y → true ≡ true) × (Le (suc_ℤ y) (pos zero) → false ≡ true))).0 v2 (λ r f c. c))),
     (λ n. Machine.impossible (Machine.before n v)))),
   (λ n. ((λ _. refl), (λ c. Machine.impossible c))))
"""
LINK=HEAD+"""use vox.Rate
use vox.Quote
use vox.Checkout

pub whole : (lo hi : ℤ) → Le lo (pred_ℤ (pos zero)) → Le (suc_ℤ (pos zero)) hi → (p : ℤ) → Le lo p → Le p hi →
  Machine.atMost (Machine.value (pos zero)) (Checkout.checkout (Quote.quote Rate.price) lo hi p) (λ b. b ≡ true)
whole = Checkout.charged (Quote.quote Rate.price) (Quote.meets Rate.price Rate.meets)
"""
LIB={n:(V/(n.lower()+".in")).read_bytes() for n in ("Machine","Contract")}
def run(label,mods,claims,expect=True):
    names=[m for m in ("RateApi","QuoteApi","Rate","Quote","Checkout","Link") if m in mods]
    files={"Lib.antt":("pub mod Code\n"+"".join(f"pub mod {n}\n" for n in names)).encode(),
           "Code.antt":b"pub mod Machine\npub mod Contract\n",
           **{f"Code/{n}.antt":b for n,b in LIB.items()},**{n+".antt":s.encode() for n,s in mods.items()}}
    root=Path(tempfile.mkdtemp(prefix="chain-",dir=sys.argv[1])); (root/"Lib.antt").write_bytes(files["Lib.antt"])
    t=time.monotonic()
    try:
        out,_=replay.kernel_run(root,files["Lib.antt"],4,claims,{},modules=files); ok=True
        tail=[l for l in out.partition("kernel replay -----")[2].splitlines() if "axioms:" in l or l=="passed"]
    except Exception as e:
        ok=False; log=(root/"log").read_text() if (root/"log").exists() else ""
        tail=[l for l in log.split("Vox elaboration")[-1].splitlines() if l.startswith("src/") and "admitted, 0 rej" not in l and "warning" not in l][:4] or [str(e)[-900:]]
    good=ok==expect and (ok or any("Quote.antt" in t and "TypeMismatch" in t for t in tail))
    print(("OK  " if good else "BAD "),label,"accepted" if ok else "refused",f"{time.monotonic()-t:.1f}s"); print("   ","\n    ".join(tail),flush=True)
    return good
api=interface(STRONG); weak=interface(WEAK)
jobs=[("bottom alone",{"RateApi":api,"Rate":RATE},["Rate.meets"],True),
 ("middle, no Rate implementation",{"RateApi":api,"QuoteApi":api,"Quote":QUOTE},["Quote.meets"],True),
 ("top, no implementations",{"QuoteApi":api,"Checkout":CHECKOUT},["Checkout.charged"],True),
 ("linked",{"RateApi":api,"QuoteApi":api,"Rate":RATE,"Quote":QUOTE,"Checkout":CHECKOUT,"Link":LINK},["Link.whole"],True),
 ("private change at the bottom",{"RateApi":api,"Rate":RATE2},["Rate.meets"],True),
 ("weakened bottom rule, bottom itself",{"RateApi":weak,"Rate":RATE.replace("((λ _. refl), (λ c. Machine.impossible c))","refl").replace("((λ _. refl), (λ c. Machine.impossible (Machine.before c v)))","refl")},["Rate.meets"],True),
 ("weakened bottom rule, middle",{"RateApi":weak,"QuoteApi":api,"Quote":QUOTE},["Quote.meets"],False)]
assert RATE2!=RATE
with ThreadPoolExecutor(3) as x: r=list(x.map(lambda a:run(*a),jobs))
sys.exit(not all(r))
