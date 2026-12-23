Compare the imperative loop, the map and the worker with a shared input.

  $ . ../test.sh
  $ check negative.ml
  Both AnTT kernels checked 4 claims and 24 scheduler claims without axioms.
  negative.ml
       1  inverted  safety by Vox
       9  original  contract by Vox
      20  direct  contract by Vox
      24  batch  contract by Vox
  batch checks ~jobs then ~grain and rejects nonpositive values.
  batch requires pool on its owning coordinator inside with_pool with no other active batch.
  original ensures_each inverted
  direct same_as original
  batch same_as original
  $ run main negative.ml
  255 255 254 127 0 0
  $ cp tests/native.ml native.ml
  $ run native negative.ml
  192 replacements passed
  $ change negative.ml '
  > let batch pool ~jobs ~grain pixels =
  >   Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length pixels)
  >     (fun i -> max 0 (255 - max 0 (Iarray.get pixels i)))
  > [@@vox.same_as original]
  > ' '' > plain.ml
  $ check plain.ml
  Both AnTT kernels checked 3 claims without axioms.
  plain.ml
       1  inverted  safety by Vox
       9  original  contract by Vox
      20  direct  contract by Vox
  original ensures_each inverted
  direct same_as original
  $ cat > standalone.ml <<'EOF'
  > let () =
  >   let xs = [: min_int; 0; 1; 128; 255; max_int :] in
  >   let expected = [: 255; 255; 254; 127; 0; 0 :] in
  >   if Plain.direct xs <> expected || Plain.original xs <> expected then failwith "direct";
  >   print_endline "same negative"
  > EOF
  $ run standalone plain.ml
  same negative
  $ change negative.ml '
  > let batch pool ~jobs ~grain pixels =
  >   Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length pixels)
  >     (fun i -> max 0 (255 - max 0 (Iarray.get pixels i)))
  > [@@vox.same_as original]
  > ' '' | change - 'map (fun x -> 255 - min 255 (max 0 x)' 'mapi (fun i x ->
  >     let y = 255 - min 255 (max 0 x) in
  >     if i = 1 then min 254 y else y' > wrong.ml
  $ vox diagnose wrong.ml --run
  wrong.ml:21:3: V110 direct with pixels = [: 0; -1 :], callback position 1 fails because it returned 254 where original returned 255. Native replay confirmed the first difference at position 1.
  [1]
  $ vox diagnose wrong.ml --max-elements 7 --run
  wrong.ml:21:3: V110 direct with pixels = [: 0; -1 :], callback position 1 fails because it returned 254 where original returned 255. Native replay needs 8 elements. Raise --max-elements to run it.
  [1]
  $ cat > flags.ml <<'EOF'
  > let original (xs : int iarray) = Iarray.map (fun _ -> true) xs
  > let fresh (xs : int iarray) = Iarray.init (Iarray.length xs) (fun _ -> true)
  > [@@vox.same_as original]
  > EOF
  $ vox model flags.ml --goal fresh
  -- abbrev pub Goal_fresh : Type 0
  -- Goal_fresh =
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
  --   Reference.Equivalent (fresh lo₀ hi₀ p₀) (original lo₀ hi₀ p₀) (λ _. Unit {0})
  -- 
  -- pub finish_fresh : (lo₀ : ℤ) →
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
  --   Direct.Safe (fresh lo₀ hi₀ p₀) (Reference.agrees (original lo₀ hi₀ p₀) (λ _. Unit {0})) →
  --   Reference.Equivalent (fresh lo₀ hi₀ p₀) (original lo₀ hi₀ p₀) (λ _. Unit {0})
  -- finish_fresh lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ =
  --   Reference.replace (fresh lo₀ hi₀ p₀) (original lo₀ hi₀ p₀) (λ _. Unit {0}) refl h₈
  proof_fresh : Code.Goal_fresh
  proof_fresh lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ = 
    Code.finish_fresh lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ (λ i live. ?)
  $ cat > flags.antt <<'EOF'
  > proof_fresh : Code.Goal_fresh
  > proof_fresh lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ =
  >   Code.finish_fresh lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ (λ i live. ?)
  > EOF
  $ check flags.ml
  flags.antt:3:95: V302 Unfinished AnTT goal ? in `proof_fresh`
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
      live : vox.Code.Machine.Index (vox.Code.fresh lo₀ hi₀ p₀).0 i  (computed: vox.Code.Machine.Index p₀.0 i)
    ⊢   Unit {0}
      × ( (   (   (x : ℕ)
                × pos 0 +ℤ pos x ≡ i )
            × ( (x : ℕ)
            × suc_ℤ i +ℤ pos x ≡ p₀.0 ))
      × ( vox.Code.Machine.Index p₀.0 i →
            true ≡ true ))
      (computed from: ((vox.Code.fresh lo₀ hi₀ p₀).1 i).0 (vox.Code.Reference.agrees (vox.Code.original lo₀ hi₀ p₀) (λ x. Unit {0}) i))
      (to paste this, add: from std.Bool use true; from std.Int use negsuc, pos, pred_ℤ, suc_ℤ, ℤ, ◌+ℤ◌; from std.Nat use ℕ; from std.Path use ◌≡◌)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ cat > flags.antt <<'EOF'
  > from std.Path use refl
  > 
  > proof_fresh : Code.Goal_fresh
  > proof_fresh lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ =
  >   Code.finish_fresh lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ (λ i live. (tt, (live, λ _. refl)))
  > EOF
  $ check flags.ml
  Both AnTT kernels checked 2 claims without axioms.
  flags.ml
       1  original  safety by Vox
       2  fresh  exact goal proof_fresh in flags.antt:3
  fresh same_as original
  $ edit flags.ml 'map (fun _ -> true' 'map (fun _ -> false'
  $ check flags.ml
  flags.antt:5:113: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `proof_fresh`: expected type `(vox.Code.Checked.value false).0 (λ y. y ≡ true)`, but this has type `false ≡ false`
    computed as far as they go, the two types are `Path Bool false true` (expected) and `Path Bool false false` (found)
    (to paste this, add: from std.Bool use Bool, false, true; from std.Path use ◌≡◌)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ edit negative.mli ': int iarray -> int iarray
  >   [@@vox.same_as original]' ': int iarray -> int iarray
  >   '
  $ check negative.ml
  negative.ml:22:1: V301 declare the same [@@vox.same_as original] in negative.mli
  [1]
