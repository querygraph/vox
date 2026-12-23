Install and run the cursor. The driver itself has no AnTT dependencies.

  $ . ../test.sh
  $ check counter.ml
  Both AnTT kernels checked 2 claims without axioms.
  counter.ml
       1  advance  safety by Vox
       2  forward  property by Vox
  $ run launch counter.ml
  41 becomes 42
  stays at the limit = true
  $ hide counter.ml
  $ cat > counter.ml <<'EOF'
  > let advance i = if i < max_int then i else i
  > let forward i = i <= advance i [@@vox.check]
  > EOF
  $ check counter.ml
  Both AnTT kernels checked 2 claims without axioms.
  counter.ml
       1  advance  safety by Vox
       2  forward  property by Vox
  $ cat > counter.ml <<'EOF'
  > let advance i = if i < max_int then i else i
  > let forward i = i <= advance i [@@vox.check]
  > let moves i = i = max_int || advance i = i + 1
  > [@@vox.check]
  > EOF
  $ vox diagnose counter.ml --run
  counter.ml:3:15: V110 moves with i = 0 fails because the checked property returns false. Native call produced false.
  [1]
  $ restore counter.ml
  $ edit counter.ml '@@vox.check]
  > ' '@@vox.check]
  > let moves i = i = max_int || advance i = i + 1
  > [@@vox.check]
  > '
  $ check counter.ml
  Both AnTT kernels checked 3 claims without axioms.
  counter.ml
       1  advance  safety by Vox
       2  forward  property by Vox
       3  moves  property by Vox
  $ check cursor.ml
  Both AnTT kernels checked 8 claims without axioms.
  cursor.ml
       1  advance  safety by Vox, author's law law_advance in cursor.antt:5
       4  retreat  safety by Vox
       7  forward  property by Vox
       9  next  safety by Vox
      14  cycle  safety by Vox
      15  previous (private)  safety by Vox
      16  reversible  property by Vox
  cursor.ml:14:15 uses explicit modular arithmetic.
  cursor.ml:15:18 uses explicit modular arithmetic.
  $ run main cursor.ml
  65536 cursor checks passed
  $ edit cursor.antt '     (step' '     (same'
  $ check cursor.ml
  cursor.antt:9:14: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `law_advance`: expected type `Le i (suc_ℤ i)`, but this has type `Le i i`
    computed as far as they go, the two types are `(x : ℕ) × Path ℤ (i +ℤ pos x) (suc_ℤ i)` (expected) and `(x : ℕ) × Path ℤ (i +ℤ pos x) i` (found)
    `suc_ℤ i` computes no further: `suc_ℤ` matches on `i`
    (to paste this, add: from std.Int use pos, ◌+ℤ◌; from std.Nat use ℕ)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ restore cursor.antt
  $ check cursor.ml --cases 1
  cursor.ml:1:1: V402 machine proof needs more execution paths, raise --cases
  The proof budget ran out. The result is inconclusive.
  [2]
  $ check arrays.ml
  Both AnTT kernels checked 5 claims without axioms.
  arrays.ml
       1  lookup  safety by Vox
       5  follow  safety by Vox
       7  same_slot  property by Vox
      11  same_tag  property by Vox
      20  with_sentinel  safety by Vox
  $ hide choice.antt
  $ check choice.ml
  choice.ml:2:3: V302 covered needs a proof of a true result on this path. Use vox model choice.ml --goal covered for a template.
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose choice.ml --run
  [1]
  $ vox model choice.ml --goal covered
  -- abbrev pub Goal_covered : Type 0
  -- Goal_covered =
  --   (lo₀ : ℤ) →
  --   (hi₀ : ℤ) →
  --   Machine.Le lo₀ (pred_ℤ (pos₀ zero₀)) →
  --   Machine.Le (suc_ℤ (pos₀ zero₀)) hi₀ →
  --   (cap₀ : ℤ) →
  --   Machine.Le (pos₀ zero₀) cap₀ →
  --   Machine.Le cap₀ hi₀ →
  --   (p₀ : (Machine.Buffer Bool)) →
  --   Machine.Le (pos₀ zero₀) p₀.0 →
  --   Machine.Le p₀.0 cap₀ →
  --   (p₁ : ℤ) →
  --   Machine.Le lo₀ p₁ →
  --   Machine.Le p₁ hi₀ →
  --   covered lo₀ hi₀ p₀ p₁ (λ b. b ≡ true)
  proof_covered : Code.Goal_covered
  proof_covered lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ p₁ h₁₁ h₁₂ = ?
  $ cat > choice.antt <<'EOF'
  > proof_covered : Code.Goal_covered
  > proof_covered lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ p₁ h₁₁ h₁₂ = ?
  > EOF
  $ check choice.ml
  choice.antt:2:92: V302 Unfinished AnTT goal ? in `proof_covered`
      lo₀ : ℤ
      hi₀ : ℤ
      h₂ : vox.Code.Machine.Le lo₀ (pred_ℤ (pos 0))  (computed: vox.Code.Machine.Le lo₀ (negsuc 0))
      h₃ : vox.Code.Machine.Le (suc_ℤ (pos 0)) hi₀  (computed: vox.Code.Machine.Le (pos 1) hi₀)
      cap₀ : ℤ
      h₅ : vox.Code.Machine.Le (pos 0) cap₀
      h₆ : vox.Code.Machine.Le cap₀ hi₀
      p₀ : vox.Code.Machine.Buffer Bool
      h₈ : vox.Code.Machine.Le (pos 0) p₀.0
      h₉ : vox.Code.Machine.Le p₀.0 cap₀
      p₁ : ℤ
      h₁₁ : vox.Code.Machine.Le lo₀ p₁
      h₁₂ : vox.Code.Machine.Le p₁ hi₀
    ⊢   ( vox.Code.Machine.Le (pos 0) p₁ →
              ( vox.Code.Machine.Le p₁ (pos 1) →
                    ( vox.Code.Machine.Le (pos 2) p₀.0 →
                          (   (   (x : ℕ)
                                × pos 0 +ℤ pos x ≡ p₁ )
                            × ( (x : ℕ)
                            × suc_ℤ p₁ +ℤ pos x ≡ p₀.0 ))
                        × ( (p : vox.Code.Machine.Index p₀.0 p₁) →
                              cond
                                (p₀.1 p₁ p)
                                (vox.Code.Machine.choose
                                  (vox.Code.Machine.read (vox.Code.Machine.value p₀) (vox.Code.Machine.value (pos 0)))
                                  (vox.Code.Machine.value true)
                                  (vox.Code.Machine.read (vox.Code.Machine.value p₀) (vox.Code.Machine.value (pos 1)))
                                  (λ b. b ≡ true))
                                (true ≡ true) ))
                  × ( vox.Code.Machine.Le p₀.0 (pos 1) →
                        true ≡ true ))
            × ( vox.Code.Machine.Le (pos 2) p₁ →
                  true ≡ true ))
      × ( vox.Code.Machine.Le (suc_ℤ p₁) (pos 0) →
            true ≡ true )
      (computed from: vox.Code.covered lo₀ hi₀ p₀ p₁ (λ b. b ≡ true))
      (to paste this, add: from std.Bool use Bool, cond, true; from std.Int use negsuc, pos, pred_ℤ, suc_ℤ, ℤ, ◌+ℤ◌; from std.Nat use ℕ; from std.Path use ◌≡◌)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ cat > choice.antt <<'EOF'
  > proof_covered : Code.Goal_covered → Code.Goal_covered
  > proof_covered assumed = assumed
  > EOF
  $ check choice.ml
  V301 Vox check failed. proof_covered must have exactly the generated type Code.Goal_covered
  [1]
  $ cat > choice.antt <<'EOF'
  > axiom forge : Code.Goal_covered
  > proof_covered : Code.Goal_covered
  > proof_covered = forge
  > EOF
  $ check choice.ml
  choice.antt:1:7: V301 Vox requires a proof of forge and rejects axioms
  [1]
  $ restore choice.antt
  $ vox diagnose choice.ml --run
  choice.ml:1:1: V303 Run vox check choice.ml to check proof_covered with AnTT.
  $ check choice.ml
  Both AnTT kernels checked 1 claim without axioms.
  choice.ml
       1  covered  exact goal proof_covered in choice.antt:12
  $ edit choice.ml 'get flags 1' 'get flags 0'
  $ check choice.ml
  choice.antt:20:17: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `proof_covered`: expected type `vox.Code.Machine.Le (pos 0) (pos 0)`, but this has type `vox.Code.Machine.Le z (suc_ℤ z)`
    computed as far as they go, the two types are `(x : ℕ) × Path ℤ (pos 0 +ℤ pos x) (pos 0)` (expected) and `(x : ℕ) × Path ℤ (z +ℤ pos x) (pos 1)` (found)
    (to paste this, add: from std.Int use ◌+ℤ◌; from std.Nat use ℕ)
  choice.antt:20:25: V302 AnTT could not discharge this obligation.
  TypeMismatch: expected type `vox.Code.Machine.Le (suc_ℤ (pos 0)) a.0`, but this has type `vox.Code.Machine.Le (suc_ℤ (suc_ℤ (pos 0))) a.0` (in `proof_covered`)
  choice.antt:25:44: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `proof_covered`: expected type `vox.Code.Machine.Index a.0 one`, but this has type `vox.Code.Machine.Index a.0 (pos 0)`
    the slip may lie here, or in `step one`, which decided the implicit argument {x} of `before`
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ cat > bad.ml <<'EOF'
  > let f i = if i <= max_int then i + 1 else i
  > EOF
  $ vox diagnose bad.ml --run
  bad.ml:1:32: V110 f with i = max_int fails because max_int + 1 wraps to min_int. Native call produced -4611686018427387904.
  [1]
  $ vox diagnose bad.ml --stdin --run
  bad.ml:1:1: V201 expected at least one type or function
  [1]
  $ cat > bad.ml <<'EOF'
  > let f i = i - 1
  > EOF
  $ vox diagnose bad.ml --run
  bad.ml:1:11: V110 f with i = min_int fails because min_int - 1 wraps to max_int. Native call produced 4611686018427387903.
  [1]
  $ vox diagnose bad.ml --stdin --run
  bad.ml:1:1: V201 expected at least one type or function
  [1]
  $ cat > bad.ml <<'EOF'
  > let f i = i + 1 - 1 = i [@@vox.check]
  > EOF
  $ vox diagnose bad.ml --run
  bad.ml:1:11: V110 f with i = max_int fails because max_int + 1 wraps to min_int. Native call produced true.
  [1]
  $ vox diagnose bad.ml --stdin --run
  bad.ml:1:1: V201 expected at least one type or function
  [1]
  $ cat > bad.ml <<'EOF'
  > let f i = let _ = i - 1 in false
  > EOF
  $ vox diagnose bad.ml --run
  bad.ml:1:19: V110 f with i = min_int fails because min_int - 1 wraps to max_int. Native call produced false.
  [1]
  $ vox diagnose bad.ml --stdin --run
  bad.ml:1:1: V201 expected at least one type or function
  [1]
  $ cat > bad.ml <<'EOF'
  > let f a i d = if 0 <= i && i <= Iarray.length a then Iarray.get a i else d
  > EOF
  $ vox diagnose bad.ml --run
  bad.ml:1:54: V110 f with a = [: :], i = 0, d = false fails because index 0 is outside an array of length 0. Native call produced Invalid_argument "index out of bounds".
  [1]
  $ vox diagnose bad.ml --stdin --run
  bad.ml:1:1: V201 expected at least one type or function
  [1]
  $ cat > bad.ml <<'EOF'
  > let f a b i d = if 0 <= i && i < Iarray.length a then Iarray.get b i else d
  > EOF
  $ vox diagnose bad.ml --run
  bad.ml:1:55: V110 f with a = [: false :], b = [: :], i = 0, d = false fails because index 0 is outside an array of length 0. Native call produced Invalid_argument "index out of bounds".
  [1]
  $ vox diagnose bad.ml --stdin --run
  bad.ml:1:1: V201 expected at least one type or function
  [1]
  $ cat > bad.ml <<'EOF'
  > let f a = if Iarray.length a > 0 then Iarray.get a 0 + 1 else 0
  > EOF
  $ vox diagnose bad.ml --run
  bad.ml:1:39: V110 f with a = [: max_int :] fails because max_int + 1 wraps to min_int. Native call produced -4611686018427387904.
  [1]
  $ vox diagnose bad.ml --stdin --run
  bad.ml:1:1: V201 expected at least one type or function
  [1]
  $ cat > bad.ml <<'EOF'
  > let f i = (i + 1 [@vox.wrap]) > i [@@vox.check]
  > EOF
  $ vox diagnose bad.ml --run
  bad.ml:1:11: V110 f with i = max_int fails because the checked property returns false. Native call produced false.
  [1]
  $ vox diagnose bad.ml --stdin --run
  bad.ml:1:1: V201 expected at least one type or function
  [1]
  $ cat > bad.ml <<'EOF'
  > let f a i =
  >   if Iarray.length a - 1 = 1 && 0 <= i && i < Iarray.length a then
  >     not (Iarray.get a 0 && Iarray.get a 1) || Iarray.get a i
  >   else true
  > [@@vox.check]
  > EOF
  $ check bad.ml
  bad.ml:2:3: V302 f needs a proof of a true result on this path. Use vox model bad.ml --goal f for a template.
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose bad.ml --run
  [1]
  $ cat > bad.ml <<'EOF'
  > let f a = Array.get a 0
  > EOF
  $ check bad.ml
  bad.ml:1:7: V201 unsupported type array in a pure module
  Vox cannot check this construct yet. No proof was issued.
  [1]
