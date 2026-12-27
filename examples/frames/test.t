Use the installed command to prove and replay both kinds of decision.

  $ . ../test.sh
  $ check frames.ml
  Both AnTT kernels checked 5 claims without axioms.
  frames.ml
       1  fits  safety by Vox
       5  invalid  safety by Vox
       9  ready  contract by Vox
      13  rejected  contract by Vox
      17  incomplete  safety by Vox
  ready test fits
  rejected test invalid
  $ run main frames.ml
  ready true, rejected false
  ready false, rejected true
  ready true, rejected false
  incomplete true
  $ cp tests/native.ml native.ml
  $ run native frames.ml
  43131 decisions checked
  $ edit frames.mli '[@@vox.test fits]' ''
  $ check frames.ml
  frames.ml:11:1: V301 declare the same [@@vox.test fits] in frames.mli
  [1]
  $ change frames.ml 'fun n -> n >' 'fun n -> n >=' > wrong.ml
  $ vox diagnose wrong.ml --run
  wrong.ml:10:3: V110 ready with cap = 0, sizes = [: 0 :], search position 0 fails because it returned true but a scan using fits gives false. Native search returned true. Scanning with fits gave false.
  [1]
  $ change frames.ml ' n -> n <=' ' n -> n <' > wrong.ml
  $ vox diagnose wrong.ml --run
  wrong.ml:14:3: V110 rejected with cap = 0, sizes = [: 0 :], search position 0 fails because it returned false but a scan using invalid gives true. Native search returned false. Scanning with invalid gave true.
  [1]
  $ cat > wrong.ml <<'EOF'
  > let two (xs : int iarray) = Iarray.length xs >= 2
  > let enough (xs : int iarray) i =
  >   0 <= i && i < Iarray.length xs && Iarray.get xs i > 0
  > let first (xs : int iarray) = Iarray.exists (fun x -> x >= 0) xs
  > [@@vox.test enough]
  > [@@vox.requires two]
  > EOF
  $ vox diagnose wrong.ml --max-elements 1 --run
  wrong.ml:4:31: V110 first with xs = [: 0; 0 :], search position 0 fails because it returned true but a scan using enough gives false. Native replay needs 2 elements. Raise --max-elements to run it.
  [1]
  $ cat > wrong.ml <<'EOF'
  > let known (xs : int iarray) = Iarray.length xs >= 2 && Iarray.get xs 0 = 1
  > let f (xs : int iarray) = Iarray.exists (fun n -> 1 / n > 0) xs
  > [@@vox.requires known]
  > EOF
  $ check wrong.ml
  wrong.ml:2:51: V302 f needs a proof of a positive divisor. This check tries every live position. No failing search was reproduced from the start of the input. Use vox model wrong.ml --goal f for a template.
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose wrong.ml --run
  [1]
  $ cat > wrong.ml <<'EOF'
  > let f (xs : int iarray) = Iarray.for_all (fun n -> 1 / n > 0) xs
  > EOF
  $ vox diagnose wrong.ml --run
  wrong.ml:1:52: V110 f with xs = [: 0 :], search position 0 fails because dividing 1 by zero raises Division_by_zero. Native call produced Division_by_zero.
  [1]
  $ cat > wrong.ml <<'EOF'
  > let f (a : int iarray) = Iarray.exists (fun _ -> false) a [@@vox.check]
  > EOF
  $ check wrong.ml
  wrong.ml:1:26: V110 f with a = [: :] fails because the checked property returns false.
  The model found a counterexample. To test trusted code locally, run
    vox diagnose wrong.ml --run
  [1]
  $ cat > flags.ml <<'EOF'
  > let live (_ : int iarray) (_ : int) = true
  > let first (xs : int iarray) = Iarray.for_all (fun _ -> true) xs
  > [@@vox.test live]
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
  --   Decision.Verified (first lo₀ hi₀ p₀) (run₀_live lo₀ hi₀ p₀)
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
  --   Decision.Checks (first lo₀ hi₀ p₀) (run₀_live lo₀ hi₀ p₀) →
  --   Decision.Verified (first lo₀ hi₀ p₀) (run₀_live lo₀ hi₀ p₀)
  -- finish_first lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ =
  --   Decision.verify (first lo₀ hi₀ p₀) (run₀_live lo₀ hi₀ p₀) h₈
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
      live : vox.Code.Machine.Index (vox.Code.first lo₀ hi₀ p₀).1.0 i  (computed: vox.Code.Machine.Index p₀.0 i)
    ⊢   (   (   (x : ℕ)
              × pos 0 +ℤ pos x ≡ i )
          × ( (x : ℕ)
          × suc_ℤ i +ℤ pos x ≡ p₀.0 ))
      × ( vox.Code.Machine.Index p₀.0 i →
            true ≡ true )
      (computed from: ((vox.Code.first lo₀ hi₀ p₀).1.1 i).0 (vox.Code.Search.matches (λ z₁. vox.Code.Checked.value true) i))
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
  first test live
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
