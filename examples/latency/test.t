Check the earliest result, the absence case and the order of native evaluation.

  $ . ../test.sh
  $ check timings.ml
  Both AnTT kernels checked 5 claims without axioms.
  timings.ml
       1  too_slow  safety by Vox
       4  slow  contract by Vox
       8  negative  safety by Vox
      10  clock_error  safety by Vox
      13  missing  safety by Vox
  slow first too_slow
  $ vox model timings.ml --goal slow
  -- abbrev pub Goal_slow : Type 0
  -- Goal_slow =
  --   (lo₀ : ℤ) →
  --   (hi₀ : ℤ) →
  --   Machine.Le lo₀ (pred_ℤ (pos₀ zero₀)) →
  --   Machine.Le (suc_ℤ (pos₀ zero₀)) hi₀ →
  --   (cap₀ : ℤ) →
  --   Machine.Le (pos₀ zero₀) cap₀ →
  --   Machine.Le cap₀ hi₀ →
  --   (p₀ : ℤ) →
  --   Machine.Le lo₀ p₀ →
  --   Machine.Le p₀ hi₀ →
  --   (p₁ : (Machine.Buffer ℤ)) →
  --   Machine.Le (pos₀ zero₀) p₁.0 →
  --   Machine.Le p₁.0 cap₀ →
  --   ((j : ℤ) (w : Machine.Index p₁.0 j) → Machine.Fits lo₀ hi₀ (p₁.1 j w)) →
  --   Search.Verified (slow lo₀ hi₀ p₀ p₁) (run₀_too_slow lo₀ hi₀ p₀ p₁)
  -- 
  -- pub finish_slow : (lo₀ : ℤ) →
  --   (hi₀ : ℤ) →
  --   Machine.Le lo₀ (pred_ℤ (pos₀ zero₀)) →
  --   Machine.Le (suc_ℤ (pos₀ zero₀)) hi₀ →
  --   (cap₀ : ℤ) →
  --   Machine.Le (pos₀ zero₀) cap₀ →
  --   Machine.Le cap₀ hi₀ →
  --   (p₀ : ℤ) →
  --   Machine.Le lo₀ p₀ →
  --   Machine.Le p₀ hi₀ →
  --   (p₁ : (Machine.Buffer ℤ)) →
  --   Machine.Le (pos₀ zero₀) p₁.0 →
  --   Machine.Le p₁.0 cap₀ →
  --   ((j : ℤ) (w : Machine.Index p₁.0 j) → Machine.Fits lo₀ hi₀ (p₁.1 j w)) →
  --   Search.Checks (slow lo₀ hi₀ p₀ p₁) (run₀_too_slow lo₀ hi₀ p₀ p₁) →
  --   Search.Verified (slow lo₀ hi₀ p₀ p₁) (run₀_too_slow lo₀ hi₀ p₀ p₁)
  -- finish_slow lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ p₁ h₁₁ h₁₂ h₁₃ =
  --   Search.verify (slow lo₀ hi₀ p₀ p₁) (run₀_too_slow lo₀ hi₀ p₀ p₁) h₁₁
  proof_slow : Code.Goal_slow
  proof_slow lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ p₁ h₁₁ h₁₂ h₁₃ = 
    Code.finish_slow lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ p₁ h₁₁ h₁₂ h₁₃ (λ i live. ?)
  $ run main timings.ml
  over 50 at 2
  over 80 none
  clock error at 1
  missing at 2
  $ cp tests/native.ml native.ml
  $ run native timings.ml
  27447 searches passed
  $ edit timings.mli '[@@vox.first too_slow]' ''
  $ check timings.ml
  timings.ml:6:1: V301 declare the same [@@vox.first too_slow] in timings.mli
  [1]
  $ change timings.ml 'ms -> ms >' 'ms -> ms >=' > wrong.ml
  $ vox diagnose wrong.ml --run
  wrong.ml:5:3: V110 slow with budget = 0, times = [: 0 :], search position 0 fails because it returned Some (0) but the first match of too_slow gives None. Native search returned Some (0). Scanning with too_slow gave None.
  [1]
  $ change timings.ml ' times i >' ' times i >=' > wrong.ml
  $ vox diagnose wrong.ml --run
  wrong.ml:5:3: V110 slow with budget = 0, times = [: 0 :], search position 0 fails because it returned None but the first match of too_slow gives Some (0). Native search returned None. Scanning with too_slow gave Some (0).
  [1]
  $ cat > wrong.ml <<'EOF'
  > let two (xs : int iarray) = Iarray.length xs >= 2
  > let positive (xs : int iarray) i =
  >   0 <= i && i < Iarray.length xs && Iarray.get xs i > 0
  > let first (xs : int iarray) = Iarray.find_index (fun x -> x >= 0) xs
  > [@@vox.first positive]
  > [@@vox.requires two]
  > EOF
  $ vox diagnose wrong.ml --max-elements 1 --run
  wrong.ml:4:31: V110 first with xs = [: 0; 0 :], search position 0 fails because it returned Some (0) but the first match of positive gives None. Native replay needs 2 elements. Raise --max-elements to run it.
  [1]
  $ cat > wrong.ml <<'EOF'
  > let before (xs : int iarray) i = i = 0
  > let ok (xs : int iarray) = Iarray.find_index (fun _ -> true) xs
  > [@@vox.first before]
  > EOF
  $ check wrong.ml
  wrong.ml:2:28: V302 ok needs a proof of the first match of before. This check tries every live position. No failing search was reproduced from the start of the input. Use vox model wrong.ml --goal ok for a template.
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose wrong.ml --run
  [1]
  $ cat > wrong.ml <<'EOF'
  > let f (xs : int iarray) = Iarray.find_index (fun x -> 1 / x > 0) xs
  > EOF
  $ vox diagnose wrong.ml --run
  wrong.ml:1:55: V110 f with xs = [: 0 :], search position 0 fails because dividing 1 by zero raises Division_by_zero. Native call produced Division_by_zero.
  [1]
  $ cat > flags.ml <<'EOF'
  > let live (_ : int iarray) (_ : int) = true
  > let first (xs : int iarray) = Iarray.find_index (fun _ -> true) xs
  > [@@vox.first live]
  > EOF
  $ vox model flags.ml --goal first
  -- abbrev pub Goal_first : Type 0
  -- Goal_first =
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
  --   Search.Verified (first lo₀ hi₀ p₀) (run₀_live lo₀ hi₀ p₀)
  -- 
  -- pub finish_first : (lo₀ : ℤ) →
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
  --   Search.Checks (first lo₀ hi₀ p₀) (run₀_live lo₀ hi₀ p₀) →
  --   Search.Verified (first lo₀ hi₀ p₀) (run₀_live lo₀ hi₀ p₀)
  -- finish_first lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ =
  --   Search.verify (first lo₀ hi₀ p₀) (run₀_live lo₀ hi₀ p₀) h₈
  proof_first : Code.Goal_first
  proof_first lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ = 
    Code.finish_first lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ (λ i live. ?)
  $ cat > flags.antt <<'EOF'
  > proof_first : Code.Goal_first
  > proof_first lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ =
  >   Code.finish_first lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ (λ i live. ?)
  > EOF
  $ check flags.ml
  flags.antt:3:95: V302 Unfinished AnTT goal ? in `proof_first`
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
      live : vox.Code.Machine.Index (vox.Code.first lo₀ hi₀ p₀).0 i  (computed: vox.Code.Machine.Index p₀.0 i)
    ⊢   (   (   (x : ℕ)
              × pos 0 +ℤ pos x ≡ i )
          × ( (x : ℕ)
          × suc_ℤ i +ℤ pos x ≡ p₀.0 ))
      × ( vox.Code.Machine.Index p₀.0 i →
            true ≡ true )
      (computed from: ((vox.Code.first lo₀ hi₀ p₀).1 i).0 (vox.Code.Search.matches (λ z₁. vox.Code.Checked.value true) i))
      (to paste this, add: from std.Bool use true; from std.Int use negsuc, pos, pred_ℤ, suc_ℤ, ℤ, ◌+ℤ◌; from std.Nat use ℕ; from std.Path use ◌≡◌)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ cat > flags.antt <<'EOF'
  > from std.Path use refl
  > 
  > proof_first : Code.Goal_first
  > proof_first lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ =
  >   Code.finish_first lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ (λ i live. (live, λ _. refl))
  > EOF
  $ check flags.ml
  Both AnTT kernels checked 2 claims without axioms.
  flags.ml
       1  live  safety by Vox
       2  first  exact goal proof_first in flags.antt:3
  first first live
  $ edit flags.ml ' _ -> true' ' _ -> false'
  $ check flags.ml
  flags.antt:5:108: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `proof_first`: computed as far as they go, the two types are `Path Bool true false` (expected) and `Path Bool true true` (found)
    expected type `(vox.Code.Checked.value false).0 (vox.Code.Search.matches (λ z₁. vox.Code.Checked.value true) i)`, but this has type `true ≡ true`
    (to paste this, add: from std.Bool use Bool, false, true; from std.Path use ◌≡◌)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ restore flags.ml
  $ edit flags.ml 'int) = true' 'int) = false'
  $ check flags.ml
  flags.antt:5:108: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `proof_first`: computed as far as they go, the two types are `Path Bool false true` (expected) and `Path Bool false false` (found)
    expected type `(vox.Code.Checked.value true).0 (vox.Code.Search.matches (λ z₁. vox.Code.Checked.value false) i)`, but this has type `false ≡ false`
    (to paste this, add: from std.Bool use Bool, false, true; from std.Path use ◌≡◌)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
