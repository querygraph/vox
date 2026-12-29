Each file breaks something. Vox finds an example, compiles the program and runs it to confirm
the example. An exit code of 1 means that there is a problem.

  $ for file in *.ml; do vox diagnose $file --run; echo "  exit $?"; done
  asrt.ml:1:11: V110 f with a = 0 fails because the assertion is false. Native call produced Assert_failure.
    exit 1
  data.ml:3:1: V110 Data.same Data.B returned false. The property requires true.
    exit 1
  divide.ml:1:27: V110 f with a = 4, b = 0 fails because dividing 4 by zero raises Division_by_zero. Native call produced Division_by_zero.
    exit 1
  ens.ml:2:11: V110 f with a = 100 fails because the result violates small(100, 100). Native test small returned false. Native call produced 100.
    exit 1
  No problem found in fine.ml. Run vox check for a proof.
    exit 0
  fold.ml:1:41: V110 f with xs = [: -1; min_int :], fold index 1 fails because -1 + min_int wraps to max_int. Native call produced 4611686018427387903.
    exit 1
  fra1.ml:14:3: V110 rejected with cap = 0, sizes = [: 0 :], search position 0 fails because it returned false but a scan using invalid gives true. Native search returned false. Scanning with invalid gave true.
    exit 1
  fra2.ml:10:3: V110 ready with cap = 0, sizes = [: 0 :], search position 0 fails because it returned true but a scan using fits gives false. Native search returned true. Scanning with fits gave false.
    exit 1
  get.ml:1:44: V110 f with xs = [: :], i = 0 fails because index 0 is outside an array of length 0. Native call produced Invalid_argument "index out of bounds".
    exit 1
  lim1.ml:11:3: V110 limit with ~jobs:2 ~grain:1, lo = 0, hi = 1, xs = [: -1 :], callback position 0 fails because it returned 1 where direct returned 0. Native replay confirmed the first difference at position 0.
    exit 1
  lim2.ml:23:3: V110 audit with lo = 0, hi = 0, xs = [: 0 :], callback position 0 fails because it returned Some 0 where clipped returned None. Native replay confirmed the first difference at position 0.
    exit 1
  lim3.ml:14:54: V110 limit with ~jobs:2 ~grain:1, lo = 0, hi = max_int, xs = [: max_int :], callback position 0 fails because max_int + 1 wraps to min_int. Native call produced -4611686018427387904.
    exit 1
  map.ml:1:33: V110 f with xs = [: max_int :], callback position 0 fails because max_int + 1 wraps to min_int. Native call produced -4611686018427387904.
    exit 1
  minus.ml:1:28: V110 f with a = 0, b = min_int fails because 0 - min_int wraps to min_int. Native call produced -4611686018427387904.
    exit 1
  mirror.ml:4:1: V110 Mirror.same (Mirror.Node (Mirror.Leaf, 0, (Mirror.Node (Mirror.Leaf, 0, Mirror.Leaf)))) returned false. The property requires true.
    exit 1
  never.ml:1:1: V110 wait with n = 1 never ends, because it calls itself with the same arguments again.
    exit 1
  number.ml:2:14: V110 none with l = [5001] fails because the checked property returns false. Native call produced false.
    exit 1
  opt.ml:1:26: V110 f with x = None fails because Option.get receives None. Native call produced Invalid_argument "option is None".
    exit 1
  plus.ml:1:11: V110 f with x = max_int fails because max_int + 1 wraps to min_int. Native call produced -4611686018427387904.
    exit 1
  poly.ml:3:1: V110 Poly.f [] [false] returned false. The property requires true.
    exit 1
  priv.ml:1:11: V110 g with x = max_int fails because max_int + 1 wraps to min_int. Vox can only run a function that another file can call with this value.
    exit 1
  prop.ml:1:13: V110 f with a = 0, b = -1 fails because the checked property returns false. Native call produced false.
    exit 1
  quo1.ml:8:3: V110 price with budget = 0, prices = [: 0 :], search position 0 fails because it returned None but the first match of affordable gives Some 0. Native search returned None. Scanning with affordable gave Some 0.
    exit 1
  rec.ml:2:24: V110 f with t = { a = max_int; b = false } fails because max_int + 1 wraps to min_int. Native call produced { a = -4611686018427387904; b = false }.
    exit 1
  recarr.ml:2:59: V110 f with ts = [: { a = max_int; b = false } :], callback position 0 fails because max_int + 1 wraps to min_int. Native call produced { a = -4611686018427387904; b = false }.
    exit 1
  req.ml:3:25: V110 f with a = 2 fails because the call to g requires ok(2). Native test ok returned false. Native call produced 1.
    exit 1
  win1.ml:25:3: V110 positions with n = 0, xs = [: 0 :], callback position 0 fails because the result violates kept(0, [: 0 :], 0, 1). Native test kept returned false. Native call produced 1.
    exit 1
  win2.ml:10:16: V110 clamp with xs = [: -1 :], callback position 0 fails because the result violates nonnegative([: -1 :], 0, 1). Native test nonnegative returned false. Native call produced 1.
    exit 1

An editor asks without --run, with the text that is on the screen. It counts in UTF-16.

  $ echo 'let f x = x + 1' | vox diagnose plus.ml --stdin --json
  {"file":"plus.ml","proof":false,"diagnostics":[{"source":"vox","severity":1,"code":"V110","range":{"start":{"line":0,"character":10},"end":{"line":0,"character":15}},"message":"f with x = max_int fails because max_int + 1 wraps to min_int.","data":{"path":"plus.ml","span":[[1,10],[1,15]],"code":"V110","category":"counterexample","message":"f with x = max_int fails because max_int + 1 wraps to min_int."}}]}
  [1]
  $ echo 'let f x = (* é𝄞 *) x + 1' | vox diagnose plus.ml --stdin --json | grep -o '"range".*"message"'
  "range":{"start":{"line":0,"character":20},"end":{"line":0,"character":25}},"message":"f with x = max_int fails because max_int + 1 wraps to min_int.","data":{"path":"plus.ml","span":[[1,23],[1,28]],"code":"V110","category":"counterexample","message"

A large example is not worth an allocation.

  $ vox diagnose map.ml --run --max-elements 2
  map.ml:1:33: V110 f with xs = [: max_int :], callback position 0 fails because max_int + 1 wraps to min_int. Native replay needs 4 elements. Raise --max-elements to run it.
  [1]

The functions of a file, even of one with a type error.

  $ printf 'let a x = x\nlet b = 3\nlet c = fun y -> y + true' | vox functions any.ml --stdin
  a
  c
  $ vox functions fine.ml --json
  {"format":"vox-functions-1","proof":false,"source":"9e65eb59df849d81ce8f5052c508b4029c5bd3a8a69813fba1092331ba6a2040","file":"fine.ml","functions":[{"name":"f","bytes":[0,42],"nameBytes":[4,5]}]}

What is left to prove about a function.

  $ vox model fine.ml --goal f
  -- abbrev pub Goal_f : Type 0
  -- Goal_f =
  --   (lo₀ : ℤ) →
  --   (hi₀ : ℤ) →
  --   Machine.Le lo₀ (pred_ℤ (pos₀ zero₀)) →
  --   Machine.Le (suc_ℤ (pos₀ zero₀)) hi₀ →
  --   (p₀ : ℤ) →
  --   Machine.Le lo₀ p₀ →
  --   Machine.Le p₀ hi₀ →
  --   f lo₀ hi₀ p₀ (Machine.Fits lo₀ hi₀)
  proof_f : Code.Goal_f
  proof_f lo₀ hi₀ h₂ h₃ p₀ h₅ h₆ = ?

A signature can promise a law that nobody has written yet. The model is there all the same.

  $ cat > promise.ml <<'X'
  > let twice f x = f (f x)
  > X
  $ cat > promise.mli <<'X'
  > val twice : ('a -> 'a) -> 'a -> 'a [@@vox.law]
  > X
  $ vox model promise.ml
  abbrev pub twice : {A₀ : Type 0} → (A₀ → A₀) → A₀ → A₀
  twice {A₀ = A₀} x₀ x₁ = (x₀ (x₀ x₁))

The reviewed contracts of the scheduler, in words and as each prover states them.

  $ vox explain | head -2
  Parallel.chunks — Return the mathematical ceiling of n / grain. Every executed intermediate fits a machine integer.
  Parallel.range — Return [k * grain, min(n, (k + 1) * grain)). Each live index has exactly one owner.

Nobody has to read all of it.

  $ { sleep 1; vox explain; echo "exit $?" >&2; } | true
  exit 141

  $ vox explain Parallel.chunks
  Parallel.chunks in lib/parallel.ml
  Return the mathematical ceiling of n / grain. Every executed intermediate fits a machine integer.
  Requires 0 <= n <= Sys.max_array_length, 1 <= grain <= max_int
  Effects pure
  Reviewed claims count_ok
  $ vox explain count_ok | tail -1
  lean count_ok ∀ (M A n g : Nat), A ≤ M → n ≤ A → 0 < g → g ≤ M → Vox.count M A [g, n] Vox.countTree (Leanox.chunks n g)
  $ vox explain nothing
  V301 Vox explain failed. unknown contract or claim nothing
  [1]
