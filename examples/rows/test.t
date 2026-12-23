The pixel-value contract from Rattle's number_rows, on immutable data.

  $ . ../test.sh
  $ edit rows.ml ' = width >' ' = width >='
  $ vox diagnose rows.ml --run
  rows.ml:9:15: V110 number_rows with width = 0, image = [: 0 :], callback position 0 fails because dividing 0 by zero raises Division_by_zero. Sequential publication stops at position 0. Native call produced Division_by_zero.
  [1]
  $ restore rows.ml
  $ edit rows.ml 'fun i -> i' 'fun i -> (i + 1)'
  $ vox diagnose rows.ml --run
  rows.ml:8:3: V110 number_rows with width = 1, image = [: 0; 0 :], callback position 1 fails because the result violates numbered(1, [: 0; 0 :], 1, 2). Native test numbered returned false. Native call produced 2.
  [1]
  $ restore rows.ml
  $ edit rows.mli '[@@vox.requires positive]
  >   [@@vox.ensures_each matches' '[@@vox.ensures_each matches'
  $ vox diagnose rows.ml --run
  rows.ml:17:33: V110 paint with ~jobs:2 ~grain:1, width = 0, colors = [: 0 :], callback position 0 fails because dividing 0 by zero raises Division_by_zero. Sequential publication stops at position 0. Native call produced Division_by_zero.
  [1]
  $ restore rows.mli
  $ vox model rows.ml --goal paint
  -- abbrev pub Goal_paint : Type 0
  -- Goal_paint =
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
  --   Contract.given (positive lo₀ hi₀ p₀ p₁) (Parallel.AllSettings (paint lo₀ hi₀ p₀ p₁) (λ i₀. Parallel.ensures (Contract.returns (Machine.Fits lo₀ hi₀) (matches lo₀ hi₀ p₀ p₁ i₀)) ⊥))
  -- 
  -- pub finish_paint : (lo₀ : ℤ) →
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
  --   Contract.given (positive lo₀ hi₀ p₀ p₁) (Parallel.Worker (paint lo₀ hi₀ p₀ p₁) (λ i₀. Parallel.ensures (Contract.returns (Machine.Fits lo₀ hi₀) (matches lo₀ hi₀ p₀ p₁ i₀)) ⊥)) →
  --   Contract.given (positive lo₀ hi₀ p₀ p₁) (Parallel.AllSettings (paint lo₀ hi₀ p₀ p₁) (λ i₀. Parallel.ensures (Contract.returns (Machine.Fits lo₀ hi₀) (matches lo₀ hi₀ p₀ p₁ i₀)) ⊥))
  -- finish_paint lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ p₁ h₁₁ h₁₂ h₁₃ =
  --   Checked.under (run₀_positive lo₀ hi₀ p₀ p₁) (Parallel.Worker (paint lo₀ hi₀ p₀ p₁) (λ i₀. Parallel.ensures (Contract.returns (Machine.Fits lo₀ hi₀) (matches lo₀ hi₀ p₀ p₁ i₀)) ⊥)) (Parallel.AllSettings (paint lo₀ hi₀ p₀ p₁) (λ i₀. Parallel.ensures (Contract.returns (Machine.Fits lo₀ hi₀) (matches lo₀ hi₀ p₀ p₁ i₀)) ⊥)) (Parallel.everySetting (paint lo₀ hi₀ p₀ p₁) (λ i₀. Parallel.ensures (Contract.returns (Machine.Fits lo₀ hi₀) (matches lo₀ hi₀ p₀ p₁ i₀)) ⊥) h₁₁)
  proof_paint : Code.Goal_paint
  proof_paint lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ p₁ h₁₁ h₁₂ h₁₃ = 
    Code.finish_paint lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ p₁ h₁₁ h₁₂ h₁₃ ?
  $ cat > rows.antt <<'EOF'
  > proof_paint : Code.Goal_paint
  > proof_paint lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ p₁ h₁₁ h₁₂ h₁₃ =
  >   Code.finish_paint lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ p₁ h₁₁ h₁₂ h₁₃ ?
  > EOF
  $ check rows.ml
  rows.antt:3:104: V302 Unfinished AnTT goal ? in `proof_paint`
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
    ⊢   ( vox.Code.Machine.Le (pos 1) p₀ →
          (i : ℤ) →
          vox.Code.Machine.Index p₁.0 i →
              (   (x : ℕ)
                × pos 1 +ℤ pos x ≡ p₀ )
            × ( (   (   (x : ℕ)
                      × pos 0 +ℤ pos x ≡ vox.Code.Quotient.answer i p₀ )
                  × ( (x : ℕ)
                  × suc_ℤ (vox.Code.Quotient.answer i p₀) +ℤ pos x ≡ p₁.0 ))
            × ( (p : vox.Code.Machine.Index p₁.0 (vox.Code.Quotient.answer i p₀)) →
                    (   (   (x : ℕ)
                          × lo₀ +ℤ pos x ≡ p₁.1 (vox.Code.Quotient.answer i p₀) p )
                      × ( (x : ℕ)
                      × p₁.1 (vox.Code.Quotient.answer i p₀) p +ℤ pos x ≡ hi₀ ))
                  × ( ( vox.Code.Machine.Le (pos 1) p₀ →
                            ( vox.Code.Machine.Le (pos 0) i →
                                  ( vox.Code.Machine.Le (suc_ℤ i) p₁.0 →
                                        (   (x : ℕ)
                                          × pos 1 +ℤ pos x ≡ p₀ )
                                      × ( (   (   (x : ℕ)
                                                × pos 0 +ℤ pos x ≡ vox.Code.Quotient.answer i p₀ )
                                            × ( (x : ℕ)
                                            × suc_ℤ (vox.Code.Quotient.answer i p₀) +ℤ pos x ≡ p₁.0 ))
                                      × ( (p' : vox.Code.Machine.Index p₁.0 (vox.Code.Quotient.answer i p₀)) →
                                              ( vox.Code.Machine.Le (p₁.1 (vox.Code.Quotient.answer i p₀) p) (p₁.1 (vox.Code.Quotient.answer i p₀) p') →
                                                vox.Code.Machine.Le (p₁.1 (vox.Code.Quotient.answer i p₀) p') (p₁.1 (vox.Code.Quotient.answer i p₀) p) →
                                                  true ≡ true )
                                            × ( vox.Code.Machine.Le (suc_ℤ (p₁.1 (vox.Code.Quotient.answer i p₀) p)) (p₁.1 (vox.Code.Quotient.answer i p₀) p') →
                                                  false ≡ true )
                                            × ( vox.Code.Machine.Le (suc_ℤ (p₁.1 (vox.Code.Quotient.answer i p₀) p')) (p₁.1 (vox.Code.Quotient.answer i p₀) p) →
                                                  false ≡ true ))))
                                × ( vox.Code.Machine.Le p₁.0 i →
                                      false ≡ true ))
                          × ( vox.Code.Machine.Le (suc_ℤ i) (pos 0) →
                                false ≡ true ))
                  × ( vox.Code.Machine.Le p₀ (pos 0) →
                        false ≡ true )))))
      × ( vox.Code.Machine.Le p₀ (pos 0) →
            Unit {0} )
      (computed from: vox.Code.Contract.given (vox.Code.positive lo₀ hi₀ p₀ p₁) (vox.Code.Parallel.Worker (…) (…)))
      (to paste this, add: from std.Bool use false, true; from std.Int use negsuc, pos, pred_ℤ, suc_ℤ, ℤ, ◌+ℤ◌; from std.Nat use ℕ; from std.Path use ◌≡◌)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ hide rows.antt
  $ check rows.ml
  Both AnTT kernels checked 5 claims and 24 scheduler claims without axioms.
  rows.ml
       1  positive  safety by Vox
       3  numbered  safety by Vox
       7  number_rows  contract by Vox
      11  matches  safety by Vox
      15  paint  contract by Vox
  paint checks ~jobs then ~grain and rejects nonpositive values.
  paint requires pool on its owning coordinator inside with_pool with no other active batch.
  number_rows requires positive ensures_each numbered
  paint requires positive ensures_each matches
  $ run main rows.ml
  0 0 0 1 1 1 2 2
  13 13 13 41 41 41 97 97
  $ cp tests/native.ml native.ml
  $ run native rows.ml
  90 numbered images and 450 painted images passed
