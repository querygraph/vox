Check the Guide's signed arithmetic with an installed command.

  $ . ../test.sh
  $ hide share.antt
  $ check share.ml
  share.ml:2:3: V302 indivisible needs a proof of a true result on this path. Use vox model share.ml --goal indivisible for a template.
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose share.ml --run
  [1]
  $ vox model share.ml --goal indivisible
  -- abbrev pub Goal_indivisible : Type 0
  -- Goal_indivisible =
  --   (lo₀ : ℤ) →
  --   (hi₀ : ℤ) →
  --   Machine.Le lo₀ (pred_ℤ (pos₀ zero₀)) →
  --   Machine.Le (suc_ℤ (pos₀ zero₀)) hi₀ →
  --   (p₀ : ℤ) →
  --   Machine.Le lo₀ p₀ →
  --   Machine.Le p₀ hi₀ →
  --   lo₀ ≡ Digits.minimum →
  --   hi₀ ≡ Digits.maximum →
  --   indivisible lo₀ hi₀ p₀ (λ b. b ≡ true)
  proof_indivisible : Code.Goal_indivisible
  proof_indivisible lo₀ hi₀ h₂ h₃ p₀ h₅ h₆ h₇ h₈ = ?
  $ cat > share.antt <<'EOF'
  > proof_indivisible : Code.Goal_indivisible
  > proof_indivisible lo₀ hi₀ h₂ h₃ p₀ h₅ h₆ h₇ h₈ = ?
  > EOF
  $ check share.ml
  share.antt:2:68: V302 Unfinished AnTT goal ? in `proof_indivisible`
      lo₀ : ℤ
      hi₀ : ℤ
      h₂ : vox.Code.Machine.Le lo₀ (pred_ℤ (pos 0))  (computed: vox.Code.Machine.Le lo₀ (negsuc 0))
      h₃ : vox.Code.Machine.Le (suc_ℤ (pos 0)) hi₀  (computed: vox.Code.Machine.Le (pos 1) hi₀)
      p₀ : ℤ
      h₅ : vox.Code.Machine.Le lo₀ p₀
      h₆ : vox.Code.Machine.Le p₀ hi₀
      h₇ : lo₀ ≡ vox.Code.Digits.minimum
      h₈ : hi₀ ≡ vox.Code.Digits.maximum
    ⊢   ( vox.Code.Machine.Le (pos 0) p₀ →
              ( vox.Code.Machine.Le p₀ (pos 1) →
                    (   (   (x : ℕ)
                          × lo₀ +ℤ pos x ≡ vox.Code.Machine.minus (pos 1) p₀ )
                      × ( (x : ℕ)
                      × vox.Code.Machine.minus (pos 1) p₀ +ℤ pos x ≡ hi₀ ))
                  × ( ( vox.Code.Machine.Le p₀ (vox.Code.Machine.minus (pos 1) p₀) →
                        vox.Code.Machine.Le (vox.Code.Machine.minus (pos 1) p₀) p₀ →
                          false ≡ true )
                  × ( vox.Code.Machine.Le (suc_ℤ p₀) (vox.Code.Machine.minus (pos 1) p₀) →
                        true ≡ true )
                  × ( vox.Code.Machine.Le (suc_ℤ (vox.Code.Machine.minus (pos 1) p₀)) p₀ →
                        true ≡ true )))
            × ( vox.Code.Machine.Le (pos 2) p₀ →
                  true ≡ true ))
      × ( vox.Code.Machine.Le (suc_ℤ p₀) (pos 0) →
            true ≡ true )
      (computed from: vox.Code.indivisible lo₀ hi₀ p₀ (λ b. b ≡ true))
      (to paste this, add: from std.Bool use false, true; from std.Int use negsuc, pos, pred_ℤ, suc_ℤ, ℤ, ◌+ℤ◌; from std.Nat use ℕ; from std.Path use ◌≡◌)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ restore share.antt
  $ edit share.antt 'antisymmetric a c' 'antisymmetric c a'
  $ check share.ml
  share.antt:24:11: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `proof_indivisible`: expected type `vox.Code.Machine.Le lo (vox.Code.Machine.minus one x)`, but this has type `vox.Code.Machine.Le lo (suc_ℤ z)`
    computed as far as they go, the two types are `(x' : ℕ) × Path ℤ (lo +ℤ pos x') (one +ℤ neg_ℤ x)` (expected) and `(x' : ℕ) × Path ℤ (lo +ℤ pos x') (pos 1)` (found)
    (to paste this, add: from std.Int use neg_ℤ, ◌+ℤ◌; from std.Nat use ℕ)
  share.antt:24:36: V302 AnTT could not discharge this obligation.
  TypeMismatch: expected type `vox.Code.Machine.Le (vox.Code.Machine.minus one x) hi`, but this has type `vox.Code.Machine.Le (suc_ℤ (pos 0)) hi` (in `proof_indivisible`)
  share.antt:25:41: V302 AnTT could not discharge this obligation.
  TypeMismatch: expected type `vox.Code.Machine.Le (suc_ℤ z) z`, but this has type `vox.Code.Machine.Le (vox.Code.Machine.minus one x) x` (in `proof_indivisible`)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ restore share.antt
  $ check share.ml
  Both AnTT kernels checked 1 claim without axioms.
  share.ml
       1  indivisible  exact goal proof_indivisible in share.antt:18
  $ check window.ml
  Both AnTT kernels checked 3 claims without axioms.
  window.ml
       1  get  safety by Vox
       8  clamp  safety by Vox
      10  byte  property by Vox
  $ check adjust.ml
  Both AnTT kernels checked 7 claims and 12 scheduler claims without axioms.
  adjust.ml
       1  add  safety by Vox
       7  reverse  safety by Vox
      10  plus  safety by Vox
      11  minus  safety by Vox
      12  undo  property by Vox
      14  shift  safety by Vox
      21  monotone  property by Vox
  adjust.ml:10:16 uses explicit modular arithmetic.
  adjust.ml:11:17 uses explicit modular arithmetic.
  $ run main adjust.ml window.ml share.ml
  middle 42, ends saturated true, no half true
  $ cp tests/native.ml native.ml
  $ run native adjust.ml window.ml share.ml
  65536 pairs, 12096 windows, 42 batches
  $ vox diagnose guard.ml --run
  guard.ml:2:29: V110 fits with a = [: :], start = 1, len = max_int fails because 1 + max_int wraps to min_int. Native call produced true.
  [1]
  $ change window.ml '= i && i <' '= i && i <=' > past.ml
  $ vox diagnose past.ml --run
  past.ml:5:8: V110 get with a = [: :], start = 0, len = 0, i = 0, absent = false fails because index 0 is outside an array of length 0. Native call produced Invalid_argument "index out of bounds".
  [1]
  $ cat > lost.ml <<'EOF'
  > let ok x y = x + y - y = x [@@vox.check]
  > EOF
  $ vox diagnose lost.ml --run
  lost.ml:1:14: V110 ok with x = -1, y = min_int fails because -1 + min_int wraps to max_int. Native call produced true.
  [1]
  $ cat > wrap.ml <<'EOF'
  > let inc x y = y < 0 || (x + y [@vox.wrap]) >= x [@@vox.check]
  > EOF
  $ vox diagnose wrap.ml --run
  wrap.ml:1:15: V110 inc with x = 1, y = max_int fails because the checked property returns false. Native call produced false.
  [1]
  $ cat > reverse.ml <<'EOF'
  > let reverse x = -x
  > EOF
  $ vox diagnose reverse.ml --run
  reverse.ml:1:17: V110 reverse with x = min_int fails because -(min_int) wraps to min_int. Native call produced -4611686018427387904.
  [1]
  $ cat > constant.ml <<'EOF'
  > let smaller x = x - 0x1234
  > EOF
  $ vox diagnose constant.ml --run
  constant.ml:1:17: V110 smaller with x = -4611686018427383245 fails because -4611686018427383245 - 4660 wraps to max_int. Native call produced 4611686018427387903.
  [1]
