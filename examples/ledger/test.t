Exercise an immutable fold, including establishment, preservation and return.

  $ . ../test.sh
  $ check ledger.ml
  Both AnTT kernels checked 8 claims without axioms.
  ledger.ml
       1  counted (private)  safety by Vox
       3  within  safety by Vox
       5  count  contract by Vox
      10  credit (private)  safety by Vox
      15  valid  safety by Vox
      16  retained (private)  safety by Vox
      18  covered  safety by Vox
      21  total  contract by Vox
  count ensures within invariant counted
  total requires valid ensures covered invariant retained
  $ vox model ledger.ml --goal count
  -- abbrev pub Goal_count : Type 0
  -- Goal_count =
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
  --   Fold.Verified (Machine.Fits lo₀ hi₀) (count lo₀ hi₀ p₀) (run₀_counted lo₀ hi₀ p₀) (Contract.returns (Machine.Fits lo₀ hi₀) (within lo₀ hi₀ p₀))
  -- 
  -- pub finish_count : (lo₀ : ℤ) →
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
  --   Fold.Checks (Machine.Fits lo₀ hi₀) (count lo₀ hi₀ p₀) (run₀_counted lo₀ hi₀ p₀) (Contract.returns (Machine.Fits lo₀ hi₀) (within lo₀ hi₀ p₀)) →
  --   Fold.Verified (Machine.Fits lo₀ hi₀) (count lo₀ hi₀ p₀) (run₀_counted lo₀ hi₀ p₀) (Contract.returns (Machine.Fits lo₀ hi₀) (within lo₀ hi₀ p₀))
  -- finish_count lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ =
  --   Fold.verify (Machine.Fits lo₀ hi₀) (count lo₀ hi₀ p₀) (run₀_counted lo₀ hi₀ p₀) (Contract.returns (Machine.Fits lo₀ hi₀) (within lo₀ hi₀ p₀)) h₈
  proof_count : Code.Goal_count
  proof_count lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ = 
    Code.finish_count lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ (?, (λ i live x bounds. ?), (λ x bounds. ?))
  $ vox model ledger.ml --goal total
  -- abbrev pub Goal_total : Type 0
  -- Goal_total =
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
  --   lo₀ ≡ Digits.minimum →
  --   hi₀ ≡ Digits.maximum →
  --   cap₀ ≡ Digits.arrayLimit →
  --   Contract.given (valid lo₀ hi₀ p₀ p₁) (Fold.Verified (Machine.Fits lo₀ hi₀) (total lo₀ hi₀ p₀ p₁) (run₀_retained lo₀ hi₀ p₀ p₁) (Contract.returns (Machine.Fits lo₀ hi₀) (covered lo₀ hi₀ p₀ p₁)))
  -- 
  -- pub finish_total : (lo₀ : ℤ) →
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
  --   lo₀ ≡ Digits.minimum →
  --   hi₀ ≡ Digits.maximum →
  --   cap₀ ≡ Digits.arrayLimit →
  --   Contract.given (valid lo₀ hi₀ p₀ p₁) (Fold.Checks (Machine.Fits lo₀ hi₀) (total lo₀ hi₀ p₀ p₁) (run₀_retained lo₀ hi₀ p₀ p₁) (Contract.returns (Machine.Fits lo₀ hi₀) (covered lo₀ hi₀ p₀ p₁))) →
  --   Contract.given (valid lo₀ hi₀ p₀ p₁) (Fold.Verified (Machine.Fits lo₀ hi₀) (total lo₀ hi₀ p₀ p₁) (run₀_retained lo₀ hi₀ p₀ p₁) (Contract.returns (Machine.Fits lo₀ hi₀) (covered lo₀ hi₀ p₀ p₁)))
  -- finish_total lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ p₁ h₁₁ h₁₂ h₁₃ h₁₄ h₁₅ h₁₆ =
  --   Checked.under (run₀_valid lo₀ hi₀ p₀ p₁) (Fold.Checks (Machine.Fits lo₀ hi₀) (total lo₀ hi₀ p₀ p₁) (run₀_retained lo₀ hi₀ p₀ p₁) (Contract.returns (Machine.Fits lo₀ hi₀) (covered lo₀ hi₀ p₀ p₁))) (Fold.Verified (Machine.Fits lo₀ hi₀) (total lo₀ hi₀ p₀ p₁) (run₀_retained lo₀ hi₀ p₀ p₁) (Contract.returns (Machine.Fits lo₀ hi₀) (covered lo₀ hi₀ p₀ p₁))) (Fold.verify (Machine.Fits lo₀ hi₀) (total lo₀ hi₀ p₀ p₁) (run₀_retained lo₀ hi₀ p₀ p₁) (Contract.returns (Machine.Fits lo₀ hi₀) (covered lo₀ hi₀ p₀ p₁)) h₁₁)
  proof_total : Code.Goal_total
  proof_total lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ p₁ h₁₁ h₁₂ h₁₃ h₁₄ h₁₅ h₁₆ = 
    Code.finish_total lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ p₁ h₁₁ h₁₂ h₁₃ h₁₄ h₁₅ h₁₆ ?
  $ run main ledger.ml
  3 accepted, balance 59
  stops at max_int = true
  $ cp tests/native.ml native.ml
  $ run native ledger.ml
  4682 counts and 23410 balances passed
  $ change ledger.ml ' covered]
  > ' ' covered]
  > 
  > ' | change - ' else n) 0' ' else n) 1' > mistake.ml
  $ vox diagnose mistake.ml --run
  mistake.ml:6:3: V110 count with xs = [: :] fails because the invariant counted([: :], 0, 1) fails at the initial value. Native test counted returned false. Native call produced 1.
  [1]
  $ change ledger.ml ' covered]
  > ' ' covered]
  > 
  > ' | change - 'then n + 1' 'then n + 2' > mistake.ml
  $ vox diagnose mistake.ml --run
  mistake.ml:6:3: V110 count with xs = [: 0 :] fails because the invariant counted([: 0 :], 1, 2) fails after 1 element. Native test counted returned false. Native call produced 2.
  [1]
  $ change ledger.ml ' covered]
  > ' ' covered]
  > 
  > ' | change - ' n && n <=' ' n && n <' > mistake.ml
  $ vox diagnose mistake.ml --run
  mistake.ml:6:3: V110 count with xs = [: :] fails because the result violates within([: :], 0). Native test within returned false. Native call produced 0.
  [1]
  $ cat > mistake.ml <<'EOF'
  > let sum xs = Iarray.fold_left ( + ) 0 xs
  > EOF
  $ vox diagnose mistake.ml --run
  mistake.ml:1:31: V110 sum with xs = [: -1; min_int :], fold index 1 fails because -1 + min_int wraps to max_int. Native call produced 4611686018427387903.
  [1]
  $ cat > mistake.ml <<'EOF'
  > let f xs = Iarray.fold_left (fun n x -> let _ = n + x in x) 0 xs
  > EOF
  $ vox diagnose mistake.ml --run
  mistake.ml:1:49: V110 f with xs = [: -1; min_int :], fold index 1 fails because -1 + min_int wraps to max_int. Native call produced -4611686018427387904.
  [1]
  $ cat > mistake.ml <<'EOF'
  > let counted (_ : int iarray) (_ : int) total = 0 <= total
  > 
  > let within (xs : int iarray) n = 0 <= n && n <= Iarray.length xs
  > 
  > let count xs =
  >   Iarray.fold_left (fun n x -> if x >= 0 then n + 1 else n) 0 xs
  > [@@vox.invariant counted]
  > [@@vox.ensures within]
  > 
  > let credit (n : int) x =
  >   if x <= 0 then n
  >   else if max_int - x < n then max_int
  >   else n + x
  > 
  > let valid (start : int) (_ : int iarray) = start >= 0
  > let retained (start : int) (_ : int iarray) (_ : int) balance =
  >   0 <= balance && start <= balance
  > let covered (start : int) (_ : int iarray) balance =
  >   0 <= balance && start <= balance
  > 
  > let total start xs = Iarray.fold_left credit start xs
  > [@@vox.requires valid]
  > [@@vox.invariant retained]
  > [@@vox.ensures covered]
  > EOF
  $ check mistake.ml
  mistake.ml:6:47: V302 count needs a proof of a result within min_int and max_int for the fold's induction step. The invariant counted may be too weak. No example was found starting from the initial value on a short input. Use vox model mistake.ml --goal count for a template.
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose mistake.ml --run
  [1]
  $ cat > stay.ml <<'EOF'
  > let stay (initial : int) (xs : int iarray) =
  >   Iarray.fold_left (fun x _ -> x) initial xs
  > EOF
  $ vox model stay.ml --goal stay
  -- abbrev pub Goal_stay : Type 0
  -- Goal_stay =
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
  --   Fold.Verified (Machine.Fits lo₀ hi₀) (stay lo₀ hi₀ p₀ p₁) Fold.unrestricted (Machine.Fits lo₀ hi₀)
  -- 
  -- pub finish_stay : (lo₀ : ℤ) →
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
  --   Fold.Checks (Machine.Fits lo₀ hi₀) (stay lo₀ hi₀ p₀ p₁) Fold.unrestricted (Machine.Fits lo₀ hi₀) →
  --   Fold.Verified (Machine.Fits lo₀ hi₀) (stay lo₀ hi₀ p₀ p₁) Fold.unrestricted (Machine.Fits lo₀ hi₀)
  -- finish_stay lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ p₁ h₁₁ h₁₂ h₁₃ =
  --   Fold.verify (Machine.Fits lo₀ hi₀) (stay lo₀ hi₀ p₀ p₁) Fold.unrestricted (Machine.Fits lo₀ hi₀) h₁₁
  proof_stay : Code.Goal_stay
  proof_stay lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ p₁ h₁₁ h₁₂ h₁₃ = 
    Code.finish_stay lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ p₁ h₁₁ h₁₂ h₁₃ (?, (λ i live x bounds. ?), (λ x bounds. ?))
  $ cat > stay.antt <<'EOF'
  > proof_stay : Code.Goal_stay
  > proof_stay lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ p₁ h₁₁ h₁₂ h₁₃ =
  >   Code.finish_stay lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ p₁ h₁₁ h₁₂ h₁₃ (?, (λ i live x bounds. ?), (λ x bounds. ?))
  > EOF
  $ check stay.ml
  stay.antt:3:104: V302 Unfinished AnTT goal ? in `proof_stay`
      lo₀ : ℤ
      hi₀ : ℤ
      h₂ : vox.Code.Machine.Le lo₀ (pred_ℤ (pos 0))  (computed: vox.Code.Machine.Le lo₀ (negsuc 0))
      h₃ : vox.Code.Machine.Le (suc_ℤ (pos 0)) hi₀  (computed: vox.Code.Machine.Le (pos 1) hi₀)
      cap₀ : ℤ
      h₅ : vox.Code.Machine.Le (pos 0) cap₀
      h₆ : vox.Code.Machine.Le cap₀ hi₀
      p₀ : ℤ
      h₈ : vox.Code.Machine.Le lo₀ p₀
      h₉ : vox.Code.Machine.Le p₀ hi₀
      p₁ : vox.Code.Machine.Buffer ℤ
      h₁₁ : vox.Code.Machine.Le (pos 0) p₁.0
      h₁₂ : vox.Code.Machine.Le p₁.0 cap₀
      h₁₃ : (j : ℤ) → (w : vox.Code.Machine.Index p₁.0 j) → vox.Code.Machine.Fits lo₀ hi₀ (p₁.1 j w)
    ⊢   (   (   (x : ℕ)
              × lo₀ +ℤ pos x ≡ p₀ )
          × ( (x : ℕ)
          × p₀ +ℤ pos x ≡ hi₀ ))
      × true ≡ true
      (computed from: vox.Code.Fold.Start (vox.Code.Machine.Fits lo₀ hi₀) (vox.Code.stay lo₀ hi₀ p₀ p₁) vox.Code.Fold.unrestricted)
  stay.antt:3:128: V302 Unfinished AnTT goal ? in `proof_stay`
      lo₀ : ℤ
      hi₀ : ℤ
      h₂ : vox.Code.Machine.Le lo₀ (pred_ℤ (pos 0))  (computed: vox.Code.Machine.Le lo₀ (negsuc 0))
      h₃ : vox.Code.Machine.Le (suc_ℤ (pos 0)) hi₀  (computed: vox.Code.Machine.Le (pos 1) hi₀)
      cap₀ : ℤ
      h₅ : vox.Code.Machine.Le (pos 0) cap₀
      h₆ : vox.Code.Machine.Le cap₀ hi₀
      p₀ : ℤ
      h₈ : vox.Code.Machine.Le lo₀ p₀
      h₉ : vox.Code.Machine.Le p₀ hi₀
      p₁ : vox.Code.Machine.Buffer ℤ
      h₁₁ : vox.Code.Machine.Le (pos 0) p₁.0
      h₁₂ : vox.Code.Machine.Le p₁.0 cap₀
      h₁₃ : (j : ℤ) → (w : vox.Code.Machine.Index p₁.0 j) → vox.Code.Machine.Fits lo₀ hi₀ (p₁.1 j w)
      i : ℤ
      live : vox.Code.Machine.Index (vox.Code.stay lo₀ hi₀ p₀ p₁).0 i  (computed: vox.Code.Machine.Index p₁.0 i)
      x : ℤ
      bounds : vox.Code.Machine.Fits lo₀ hi₀ x
    ⊢   (   (   (x' : ℕ)
              × pos 0 +ℤ pos x' ≡ i )
          × ( (x' : ℕ)
          × suc_ℤ i +ℤ pos x' ≡ p₁.0 ))
      × ( vox.Code.Machine.Index p₁.0 i →
              (   (   (x' : ℕ)
                    × lo₀ +ℤ pos x' ≡ x )
                × ( (x' : ℕ)
                × x +ℤ pos x' ≡ hi₀ ))
            × true ≡ true )
      (computed from: vox.Code.Fold.When (vox.Code.Fold.unrestricted i x) (((…).2 i x).0 (λ x'. vox.Code.Machine.Fits lo₀ hi₀ x' × (…).0 (…))))
      (`suc_ℤ i` computes no further: `suc_ℤ` matches on `i`)
  stay.antt:3:146: V302 Unfinished AnTT goal ? in `proof_stay`
      lo₀ : ℤ
      hi₀ : ℤ
      h₂ : vox.Code.Machine.Le lo₀ (pred_ℤ (pos 0))  (computed: vox.Code.Machine.Le lo₀ (negsuc 0))
      h₃ : vox.Code.Machine.Le (suc_ℤ (pos 0)) hi₀  (computed: vox.Code.Machine.Le (pos 1) hi₀)
      cap₀ : ℤ
      h₅ : vox.Code.Machine.Le (pos 0) cap₀
      h₆ : vox.Code.Machine.Le cap₀ hi₀
      p₀ : ℤ
      h₈ : vox.Code.Machine.Le lo₀ p₀
      h₉ : vox.Code.Machine.Le p₀ hi₀
      p₁ : vox.Code.Machine.Buffer ℤ
      h₁₁ : vox.Code.Machine.Le (pos 0) p₁.0
      h₁₂ : vox.Code.Machine.Le p₁.0 cap₀
      h₁₃ : (j : ℤ) → (w : vox.Code.Machine.Index p₁.0 j) → vox.Code.Machine.Fits lo₀ hi₀ (p₁.1 j w)
      x : ℤ
      bounds : vox.Code.Machine.Fits lo₀ hi₀ x
    ⊢   (   (x' : ℕ)
          × lo₀ +ℤ pos x' ≡ x )
      × ( (x' : ℕ)
      × x +ℤ pos x' ≡ hi₀ )
      (computed from: vox.Code.Fold.When (vox.Code.Fold.unrestricted (vox.Code.stay lo₀ hi₀ p₀ p₁).0 x) (vox.Code.Machine.Fits lo₀ hi₀ x))
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ cat > stay.antt <<'EOF'
  > from std.Path use refl
  > 
  > proof_stay : Code.Goal_stay
  > proof_stay lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ p₁ h₁₁ h₁₂ h₁₃ =
  >   Code.finish_stay lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ p₁ h₁₁ h₁₂ h₁₃ (((h₈, h₉), refl), (λ i live x bounds. (live, λ _. (bounds, refl))), (λ x bounds. bounds))
  > EOF
  $ check stay.ml
  Both AnTT kernels checked 1 claim without axioms.
  stay.ml
       1  stay  exact goal proof_stay in stay.antt:3
  $ cat > stay.ml <<'EOF'
  > let stay (initial : int) (xs : int iarray) =
  >   Iarray.fold_left (fun x _ -> x + 1) initial xs
  > EOF
  $ check stay.ml
  stay.antt:5:161: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `proof_stay`: computed as far as they go, the two types differ only where one has `suc_ℤ x` (expected) and the other has `x` (found), in 2 places
    expected type `vox.Code.Machine.Fits lo₀ hi₀ (suc_ℤ x)`, but this has type `vox.Code.Machine.Fits lo₀ hi₀ x`
    `suc_ℤ x` computes no further: `suc_ℤ` matches on `x`
    (to paste this, add: from std.Int use suc_ℤ)
  stay.antt:5:169: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `proof_stay`: expected type `vox.Code.Machine.Fits lo₀ hi₀ (suc_ℤ x) × (vox.Code.Fold.unrestricted (suc_ℤ i) (suc_ℤ x)).0 (λ b. b ≡ true)`
    but this has type `◌≡◌ {?ℓ1} {A = ?0 lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ p₁ h₁₁ h₁₂ h₁₃ i live x bounds} (?1 lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ p₁ h₁₁ h₁₂ h₁₃ i live x bounds) (?1 lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ p₁ h₁₁ h₁₂ h₁₃ i live x bounds)`
    this proves an equation, and none is wanted here
    here `?0` is the implicit argument {A} of `refl` (introduced at 6:129), `?1` is the implicit argument {a} of `refl` (introduced at 6:129), `?ℓ1` is the level argument {ℓ} of `refl` (introduced at 6:129)
    (to paste this, add: from std.Bool use true; from std.Int use suc_ℤ; from std.Path use ◌≡◌)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
