Check a mutable buffer and an immutable traversal against a common contract.

  $ . ../test.sh
  $ check film.ml
  Both AnTT kernels checked 6 claims without axioms.
  film.ml
       1  calibrated  safety by Vox
       4  correct  safety by Vox
      12  allowed (private)  safety by Vox
      13  level (private)  contract by Vox
      17  develop  contract by Vox
      27  direct  contract by Vox
  level requires allowed
  develop requires calibrated ensures_each correct
  direct requires calibrated ensures_each correct
  $ run main film.ml
  0 0 0 1 127 255 255
  $ cp tests/native.ml native.ml
  $ run native film.ml
  526336 checked pixels
  $ cat > truth.ml <<'EOF'
  > let all (xs : int iarray) =
  >   let flags = Array.make (Iarray.length xs) false in
  >   for i = 0 to Iarray.length xs - 1 do flags.(i) <- true done;
  >   Iarray.of_array flags
  > [@@vox.check]
  > EOF
  $ vox model truth.ml --goal all
  -- abbrev pub Goal_all : Type 0
  -- Goal_all =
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
  --   Fill.Verified (all lo₀ hi₀ p₀) lo₀ hi₀ (Direct.each (λ b. b ≡ true))
  -- 
  -- pub finish_all : (lo₀ : ℤ) →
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
  --   Direct.Safe (all lo₀ hi₀ p₀) (Direct.each (λ b. b ≡ true)) →
  --   Fill.Verified (all lo₀ hi₀ p₀) lo₀ hi₀ (Direct.each (λ b. b ≡ true))
  -- finish_all lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ =
  --   Fill.verify (all lo₀ hi₀ p₀) lo₀ hi₀ (Direct.each (λ b. b ≡ true)) h₂ h₈ (Machine.before h₉ h₆)
  proof_all : Code.Goal_all
  proof_all lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ = 
    Code.finish_all lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ (λ i live. ?)
  $ cat > truth.antt <<'EOF'
  > proof_all : Code.Goal_all
  > proof_all lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ =
  >   Code.finish_all lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ (λ i live. ?)
  > EOF
  $ check truth.ml
  truth.antt:3:93: V302 Unfinished AnTT goal ? in `proof_all`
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
      live : vox.Code.Machine.Index (vox.Code.all lo₀ hi₀ p₀).0 i  (computed: vox.Code.Machine.Index p₀.0 i)
    ⊢ ((vox.Code.all lo₀ hi₀ p₀).1 i).0 (vox.Code.Direct.each (λ b. b ≡ true) i)  (computed: true ≡ true)
      (to paste this, add: from std.Bool use true; from std.Int use negsuc, pos, pred_ℤ, suc_ℤ, ℤ; from std.Path use ◌≡◌)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ cat > truth.antt <<'EOF'
  > from std.Path use refl
  > 
  > proof_all : Code.Goal_all
  > proof_all lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ =
  >   Code.finish_all lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ (λ i live. refl)
  > EOF
  $ check truth.ml
  Both AnTT kernels checked 1 claim without axioms.
  truth.ml
       1  all  exact goal proof_all in truth.antt:3
  $ change film.ml 'if raw <= black then 0 else min 255 (raw - black' 'max 0 (min 255 (raw - black)' > mistake.ml
  $ vox diagnose mistake.ml --run
  mistake.ml:14:18: V110 level with black = 1, raw = min_int fails because min_int - 1 wraps to max_int. Native call produced 255.
  [1]
  $ change film.ml '- level black raw' '- min 254 (level black raw)' > mistake.ml
  $ vox diagnose mistake.ml --run
  mistake.ml:18:3: V110 develop with black = 0, pixels = [: 255 :], output slot 0 fails because the result violates correct(0, [: 255 :], 0, 254). Native test correct returned false. Native call produced 254.
  [1]
  $ vox diagnose mistake.ml --max-elements 2 --run
  mistake.ml:18:3: V110 develop with black = 0, pixels = [: 255 :], output slot 0 fails because the result violates correct(0, [: 255 :], 0, 254). Native replay needs 4 elements. Raise --max-elements to run it.
  [1]
  $ vox diagnose mistake.ml --max-elements 3 --run
  mistake.ml:18:3: V110 develop with black = 0, pixels = [: 255 :], output slot 0 fails because the result violates correct(0, [: 255 :], 0, 254). Native replay needs 4 elements. Raise --max-elements to run it.
  [1]
  $ change film.ml '   let raw = Iarray.get pixels i' '   let raw = Iarray.get pixels (i + 1)' > mistake.ml
  $ vox diagnose mistake.ml --run
  mistake.ml:20:15: V110 develop with black = 0, pixels = [: 0 :], output slot 0 fails because index 1 is outside an array of length 1. The loop stops at slot 0 before copying the array. Native call produced Invalid_argument "index out of bounds".
  [1]
  $ change film.ml 'out
  > [@@vox.requires calibrated]
  > [@@vox.ensures_each correct]' 'out
  > ' > mistake.ml
  $ vox diagnose mistake.ml --run
  mistake.ml:21:16: V110 develop with black = 256, pixels = [: 0 :], output slot 0 fails because the call to level requires allowed(256, 0). Native test allowed returned false. Native call produced 0.
  [1]
  $ change film.ml '    out.(i' '    out.(0' > mistake.ml
  $ check mistake.ml
  mistake.ml:21:10: V201 use the loop index as the destination
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ change film.ml '    out.(i' '    if raw > black then out.(i' > mistake.ml
  $ check mistake.ml
  mistake.ml:21:5: V201 write the current slot on every branch of the loop
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ change film.ml '    out.(i' '    let alias = out in alias.(i' > mistake.ml
  $ check mistake.ml
  mistake.ml:21:17: V201 unsupported type array in a pure module
  Vox cannot check this construct yet. No proof was issued.
  [1]
