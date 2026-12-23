Use only the installed command, native compiler and published link objects.

  $ . ../test.sh
  $ hide samples.antt
  $ hide samples.mli
  $ check samples.ml
  Both AnTT kernels checked 6 claims and 12 scheduler claims without axioms.
  samples.ml
       1  raise_one  safety by Vox
       3  adjust  safety by Vox
       7  monotone  safety by Vox
      13  peaks  safety by Vox
      22  accept  safety by Vox
      30  copy  safety by Vox
  Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right].
  $ restore samples.antt
  $ restore samples.mli
  $ check samples.ml
  Both AnTT kernels checked 7 claims and 12 scheduler claims without axioms.
  samples.ml
       1  raise_one (private)  safety by Vox
       3  adjust  safety by Vox
       7  monotone  property by Vox
      13  peaks  safety by Vox
      22  accept  safety by Vox
      30  copy  safety by Vox, author's law law_copy in samples.antt:12
  $ edit samples.antt 'verify (Code.copy' 'verify (Code.other'
  $ edit samples.antt '(Code.copy' '(Code.other'
  $ edit samples.ml 'readings i)
  > ' 'readings i)
  > 
  > let other readings =
  >   Aurox.Parallel.init ~jobs:8 ~grain:64 (Iarray.length readings)
  >     (fun i -> Iarray.get readings i)
  > '
  $ edit samples.mli '@@vox.law]
  > ' "@@vox.law]
  > val other : 'a iarray -> 'a iarray
  > "
  $ check samples.ml
  V301 Vox check failed. law_copy must conclude Parallel.Verified on the compiled copy
  [1]
  $ hide pair.antt
  $ check pair.ml
  pair.ml:2:3: V302 covered needs a proof of a true result on this path. Use vox model pair.ml --goal covered for a template.
  The proof is incomplete. A small input may help explain why. To test trusted code locally, run
    vox diagnose pair.ml --run
  [1]
  $ vox model pair.ml --goal covered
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
  --   Parallel.Verified (covered lo₀ hi₀ p₀) (Parallel.result (λ b. b ≡ true) ⊥)
  -- 
  -- pub finish_covered : (lo₀ : ℤ) →
  --   (hi₀ : ℤ) →
  --   Machine.Le lo₀ (pred_ℤ (pos₀ zero₀)) →
  --   Machine.Le (suc_ℤ (pos₀ zero₀)) hi₀ →
  --   (cap₀ : ℤ) →
  --   Machine.Le (pos₀ zero₀) cap₀ →
  --   Machine.Le cap₀ hi₀ →
  --   (p₀ : (Machine.Buffer Bool)) →
  --   Machine.Le (pos₀ zero₀) p₀.0 →
  --   Machine.Le p₀.0 cap₀ →
  --   Parallel.Safe (covered lo₀ hi₀ p₀) (Parallel.result (λ b. b ≡ true) ⊥) →
  --   Parallel.Verified (covered lo₀ hi₀ p₀) (Parallel.result (λ b. b ≡ true) ⊥)
  -- finish_covered lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ =
  --   Parallel.verify (covered lo₀ hi₀ p₀) (Parallel.result (λ b. b ≡ true) ⊥) h₈ (suc-le-suc zero-le) (suc-le-suc zero-le)
  proof_covered : Code.Goal_covered
  proof_covered lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ = 
    Code.finish_covered lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ (λ i live. ?)
  $ cat > pair.antt <<'EOF'
  > proof_covered : Code.Goal_covered
  > proof_covered lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ =
  >   Code.finish_covered lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ (λ i live. ?)
  > EOF
  $ check pair.ml
  pair.antt:3:89: V302 Unfinished AnTT goal ? in `proof_covered`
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
      i : ℤ
      live : vox.Code.Machine.Index (vox.Code.covered lo₀ hi₀ p₀).0 i  (computed: vox.Code.Machine.Index p₀.0 i)
    ⊢   ( vox.Code.Machine.Le i (pos 1) →
              ( vox.Code.Machine.Le (pos 2) p₀.0 →
                    (   (   (x : ℕ)
                          × pos 0 +ℤ pos x ≡ i )
                      × ( (x : ℕ)
                      × suc_ℤ i +ℤ pos x ≡ p₀.0 ))
                  × ( (p : vox.Code.Machine.Index p₀.0 i) →
                        cond
                          (p₀.1 i p)
                          (vox.Code.Machine.value
                            (pos 0)
                            (λ x.
                              vox.Code.Machine.read
                                (vox.Code.Machine.value p₀)
                                (vox.Code.Machine.value x)
                                (λ x'.
                                  cond
                                    x'
                                    ((vox.Code.Checked.value true).0 (λ x''. (vox.Code.Checked.value (vox.Code.Parallel.value x'')).0 (vox.Code.Parallel.result (λ b. b ≡ true) ⊥ i)))
                                    ((vox.Code.Checked.read (vox.Code.Checked.value p₀) (vox.Code.Checked.value (suc_ℤ (pos 0)))).0
                                      (λ x''. (vox.Code.Checked.value (vox.Code.Parallel.value x'')).0 (vox.Code.Parallel.result (λ b. b ≡ true) ⊥ i))))))
                          (true ≡ true) ))
            × ( vox.Code.Machine.Le p₀.0 (pos 1) →
                  true ≡ true ))
      × ( vox.Code.Machine.Le (pos 2) i →
            true ≡ true )
      (computed from: ((vox.Code.covered lo₀ hi₀ p₀).3 i).0 (vox.Code.Parallel.result (λ b. b ≡ true) ⊥ i))
      (to paste this, add: from std.Bool use Bool, cond, true; from std.Int use negsuc, pos, pred_ℤ, suc_ℤ, ℤ, ◌+ℤ◌; from std.Nat use ℕ; from std.Path use ◌≡◌)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ restore pair.antt
  $ check pair.ml
  Both AnTT kernels checked 1 claim and 12 scheduler claims without axioms.
  pair.ml
       1  covered  exact goal proof_covered in pair.antt:12
  $ restore samples.antt
  $ restore samples.ml
  $ restore samples.mli
  $ run main samples.ml
  first 42, last at limit true
  negative reading
  missing reading
  $ cp tests/native.ml native.ml
  $ run native samples.ml pair.ml
  empty, edges, aliases, polymorphism and pairs passed
  $ vox diagnose limits.ml --run
  limits.ml:5:12: V110 broken with readings = [: 0; max_int :], callback position 1 fails because max_int + 1 wraps to min_int. Sequential publication stops at position 0. Native call produced Invalid_argument "first".
  [1]
  $ edit limits.ml 'then invalid_arg "first"
  >       else Iarray.get readings i + 1' '&& 1 < Iarray.length readings then Iarray.get readings 1 + 1
  >       else invalid_arg "first"'
  $ vox diagnose limits.ml --run
  limits.ml:4:51: V110 broken with readings = [: 0; max_int :], callback position 0 fails because max_int + 1 wraps to min_int. Sequential publication stops at position 1. Native call produced Invalid_argument "first".
  [1]
  $ vox diagnose limits.ml --max-elements 2 --run
  limits.ml:4:51: V110 broken with readings = [: 0; max_int :], callback position 0 fails because max_int + 1 wraps to min_int. Native replay needs 8 elements. Raise --max-elements to run it.
  [1]
