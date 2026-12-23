Compare both native answers and distinguish an in-range error from a correct one.

  $ . ../test.sh
  $ check limiter.ml
  Both AnTT kernels checked 6 claims and 24 scheduler claims without axioms.
  limiter.ml
       1  ordered  safety by Vox
       3  within  safety by Vox
       6  direct  contract by Vox
      10  limit  contract by Vox
      18  clipped  contract by Vox
      22  audit  contract by Vox
  limit checks ~jobs then ~grain and rejects nonpositive values.
  limit requires pool on its owning coordinator inside with_pool with no other active batch.
  direct requires ordered ensures_each within
  limit requires ordered same_as direct
  clipped requires ordered
  audit requires ordered same_as clipped
  $ run main limiter.ml
  -8 -8 3 8 8
  -12 . . . 11
  $ cp tests/native.ml native.ml
  $ run native limiter.ml
  84 reference pairs and 1344 pooled batches passed
  $ change limiter.ml 'same_as direct' 'ensures_each within' | change - ' hi else x' ' hi else lo' > weak.ml
  $ check weak.ml
  Both AnTT kernels checked 6 claims and 24 scheduler claims without axioms.
  weak.ml
       1  ordered  safety by Vox
       3  within  safety by Vox
       6  direct  contract by Vox
      10  limit  contract by Vox
      18  clipped  contract by Vox
      22  audit  contract by Vox
  limit checks ~jobs then ~grain and rejects nonpositive values.
  limit requires pool on its owning coordinator inside with_pool with no other active batch.
  direct requires ordered ensures_each within
  limit requires ordered ensures_each within
  clipped requires ordered
  audit requires ordered same_as clipped
  $ change limiter.ml ' hi else x' ' hi else lo' > different.ml
  $ vox diagnose different.ml --run
  different.ml:11:3: V110 limit with ~jobs:2 ~grain:1, lo = 0, hi = 1, xs = [: 1 :], callback position 0 fails because it returned 0 where direct returned 1. Native replay confirmed the first difference at position 0.
  [1]
  $ change limiter.ml ' then None' ' then Some x' > tag.ml
  $ vox diagnose tag.ml --run
  tag.ml:23:3: V110 audit with lo = 0, hi = 0, xs = [: 0 :], callback position 0 fails because it returned Some (0) where clipped returned None. Native replay confirmed the first difference at position 0.
  [1]
  $ change limiter.ml '[@@vox.requires ordered]
  > [@@vox.same_as direct' '[@@vox.same_as direct' > guard.ml
  $ check guard.ml
  guard.ml:15:1: V301 limit same_as direct. Use the same precondition on both functions.
  [1]
  $ change limiter.ml 'same_as direct' 'same_as clipped' > alias.ml
  $ check alias.ml
  alias.ml:16:1: V301 limit same_as clipped. Define the reference earlier in the implementation.
  [1]
  $ cat > flags.ml <<'EOF'
  > let baseline (xs : int iarray) = Iarray.init (Iarray.length xs) (fun _ -> true)
  > 
  > let batched (xs : int iarray) =
  >   Aurox.Parallel.init ~jobs:3 ~grain:2 (Iarray.length xs) (fun _ -> true)
  > [@@vox.same_as baseline]
  > EOF
  $ vox model flags.ml --goal batched
  -- abbrev pub Goal_batched : Type 0
  -- Goal_batched =
  --   (lo₀ : ℤ) →
  --   (hi₀ : ℤ) →
  --   Machine.Le lo₀ (pred_ℤ (pos₀ zero₀)) →
  --   Machine.Le (suc_ℤ (pos₀ zero₀)) hi₀ →
  --   (cap₀ : ℤ) →
  --   Machine.Le (pos₀ zero₀) cap₀ →
  --   Machine.Le cap₀ hi₀ →
  --   (p₀ : (Machine.Buffer ℤ)) →
  --   Machine.Le (pos₀ zero₀) p₀.0 →
  --   Machine.Le p₀.0 cap₀ →
  --   ((j : ℤ) (w : Machine.Index p₀.0 j) → Machine.Fits lo₀ hi₀ (p₀.1 j w)) →
  --   Reference.Verified (batched lo₀ hi₀ p₀) (baseline lo₀ hi₀ p₀) (λ _. Unit {0})
  -- 
  -- pub finish_batched : (lo₀ : ℤ) →
  --   (hi₀ : ℤ) →
  --   Machine.Le lo₀ (pred_ℤ (pos₀ zero₀)) →
  --   Machine.Le (suc_ℤ (pos₀ zero₀)) hi₀ →
  --   (cap₀ : ℤ) →
  --   Machine.Le (pos₀ zero₀) cap₀ →
  --   Machine.Le cap₀ hi₀ →
  --   (p₀ : (Machine.Buffer ℤ)) →
  --   Machine.Le (pos₀ zero₀) p₀.0 →
  --   Machine.Le p₀.0 cap₀ →
  --   ((j : ℤ) (w : Machine.Index p₀.0 j) → Machine.Fits lo₀ hi₀ (p₀.1 j w)) →
  --   Parallel.Safe (batched lo₀ hi₀ p₀) (Reference.matches (baseline lo₀ hi₀ p₀) (λ _. Unit {0})) →
  --   Reference.Verified (batched lo₀ hi₀ p₀) (baseline lo₀ hi₀ p₀) (λ _. Unit {0})
  -- finish_batched lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ =
  --   Reference.verify (batched lo₀ hi₀ p₀) (baseline lo₀ hi₀ p₀) (λ _. Unit {0}) refl h₈ (suc-le-suc zero-le) (suc-le-suc zero-le)
  proof_batched : Code.Goal_batched
  proof_batched lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ = 
    Code.finish_batched lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ (λ i live. ?)
  $ cat > flags.antt <<'EOF'
  > proof_batched : Code.Goal_batched
  > proof_batched lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ =
  >   Code.finish_batched lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ (λ i live. ?)
  > EOF
  $ check flags.ml
  flags.antt:3:97: V302 Unfinished AnTT goal ? in `proof_batched`
      lo₀ : ℤ
      hi₀ : ℤ
      h₂ : vox.Code.Machine.Le lo₀ (pred_ℤ (pos 0))  (computed: vox.Code.Machine.Le lo₀ (negsuc 0))
      h₃ : vox.Code.Machine.Le (suc_ℤ (pos 0)) hi₀  (computed: vox.Code.Machine.Le (pos 1) hi₀)
      cap₀ : ℤ
      h₅ : vox.Code.Machine.Le (pos 0) cap₀
      h₆ : vox.Code.Machine.Le cap₀ hi₀
      p₀ : vox.Code.Machine.Buffer ℤ
      h₈ : vox.Code.Machine.Le (pos 0) p₀.0
      h₉ : vox.Code.Machine.Le p₀.0 cap₀
      h₁₀ : (j : ℤ) → (w : vox.Code.Machine.Index p₀.0 j) → vox.Code.Machine.Fits lo₀ hi₀ (p₀.1 j w)
      i : ℤ
      live : vox.Code.Machine.Index (vox.Code.batched lo₀ hi₀ p₀).0 i  (computed: vox.Code.Machine.Index p₀.0 i)
    ⊢ ((vox.Code.batched lo₀ hi₀ p₀).3 i).0 (vox.Code.Reference.matches (vox.Code.baseline lo₀ hi₀ p₀) (λ x. Unit {0}) i)  (computed: Unit {0} × true ≡ true)
      (to paste this, add: from std.Bool use true; from std.Int use negsuc, pos, pred_ℤ, suc_ℤ, ℤ; from std.Path use ◌≡◌)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ cat > flags.antt <<'EOF'
  > from std.Path use refl
  > 
  > proof_batched : Code.Goal_batched
  > proof_batched lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ =
  >   Code.finish_batched lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ (λ i live. (tt, refl))
  > EOF
  $ check flags.ml
  Both AnTT kernels checked 2 claims and 12 scheduler claims without axioms.
  flags.ml
       1  baseline  safety by Vox
       3  batched  exact goal proof_batched in flags.antt:3
  batched same_as baseline
  $ edit flags.ml 'init (Iarray.length xs) (fun _ -> true' 'init (Iarray.length xs) (fun _ -> false'
  $ check flags.ml
  flags.antt:5:102: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `proof_batched`: expected type `((vox.Code.baseline lo₀ hi₀ p₀).1 i).0 (λ y. y ≡ true)`, but this has type `false ≡ false`
    computed as far as they go, the two types are `Path Bool false true` (expected) and `Path Bool false false` (found)
    (to paste this, add: from std.Bool use Bool, false, true; from std.Path use ◌≡◌)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
