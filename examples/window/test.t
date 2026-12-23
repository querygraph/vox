Check three standard traversals and the same per-position promise on a pool.

  $ . ../test.sh
  $ cat > truth.ml <<'EOF'
  > let all (a : int iarray) = Iarray.map (fun _ -> true) a [@@vox.check]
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
  --   Direct.Verified (all lo₀ hi₀ p₀) (Direct.each (λ b. b ≡ true))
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
  --   Direct.Verified (all lo₀ hi₀ p₀) (Direct.each (λ b. b ≡ true))
  -- finish_all lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ =
  --   Direct.verify (all lo₀ hi₀ p₀) (Direct.each (λ b. b ≡ true)) h₈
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
    ⊢   (   (   (x : ℕ)
              × pos 0 +ℤ pos x ≡ i )
          × ( (x : ℕ)
          × suc_ℤ i +ℤ pos x ≡ p₀.0 ))
      × ( vox.Code.Machine.Index p₀.0 i →
            true ≡ true )
      (computed from: ((vox.Code.all lo₀ hi₀ p₀).1 i).0 (vox.Code.Direct.each (λ b. b ≡ true) i))
      (to paste this, add: from std.Bool use true; from std.Int use negsuc, pos, pred_ℤ, suc_ℤ, ℤ, ◌+ℤ◌; from std.Nat use ℕ; from std.Path use ◌≡◌)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ cat > truth.antt <<'EOF'
  > from std.Path use refl
  > 
  > proof_all : Code.Goal_all
  > proof_all lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ =
  >   Code.finish_all lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ (λ i live. (live, λ _. refl))
  > EOF
  $ check truth.ml
  Both AnTT kernels checked 1 claim without axioms.
  truth.ml
       1  all  exact goal proof_all in truth.antt:3
  $ cat > floor.ml <<'EOF'
  > let clean x = max 0 x
  > EOF
  $ cat > floor.mli <<'EOF'
  > val clean : int -> int
  > EOF
  $ cat > linked.ml <<'EOF'
  > let clip xs = Iarray.map Floor.clean xs
  > EOF
  $ check linked.ml --using floor.ml
  Both AnTT kernels checked 1 claim without axioms.
  floor.ml
       1  clean  safety by Vox
  Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right].
  Both AnTT kernels checked 1 claim without axioms.
  linked.ml
       1  clip  safety by Vox
  Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right].
  $ cat > use_link.ml <<'EOF'
  > let () =
  >   let xs = Linked.clip [: min_int; max_int :] in
  >   if xs <> [: 0; max_int :] then failwith "bounds";
  >   print_endline "imported map"
  > EOF
  $ run use_link 'linked.ml --using floor.ml'
  imported map
  $ change window.ml '
  > let together pool ~jobs ~grain n xs =
  >   Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length xs)
  >     (fun i -> if i < Iarray.length xs - n then 0 else clean (Iarray.get xs i))
  > [@@vox.requires keep_count]
  > [@@vox.ensures_each kept]
  > ' '' > plain.ml
  $ check plain.ml
  Both AnTT kernels checked 7 claims without axioms.
  plain.ml
       1  keep_count  safety by Vox
       3  clean  safety by Vox
       5  nonnegative  safety by Vox
      10  clamp  contract by Vox
      13  kept  safety by Vox
      18  recent  contract by Vox
      24  positions  contract by Vox
  clamp ensures_each nonnegative
  recent requires keep_count ensures_each kept
  positions requires keep_count ensures_each kept
  $ cat > direct_call.ml <<'EOF'
  > let () =
  >   let xs = [: -6; 11; 35; -9; 8 :] in
  >   let result = Plain.recent 3 xs in
  >   if result <> Plain.positions 3 xs then failwith "different";
  >   Iarray.to_list result |> List.map string_of_int |> String.concat " " |> print_endline
  > EOF
  $ run direct_call plain.ml
  0 0 35 0 8
  $ change window.ml 'let together pool ~jobs ~grain n xs =
  >   Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length xs)
  >     (fun i -> if i < Iarray.length xs - n then 0 else clean (Iarray.get xs i))
  > [@@vox.requires keep_count]
  > [@@vox.ensures_each kept]
  > ' '' | change - 'if i < Iarray.length xs - n then 0 else clean x' 'if i <= Iarray.length xs - n then 0 else clean x' > mistake.ml
  $ vox diagnose mistake.ml --run
  mistake.ml:19:3: V110 recent with n = 1, xs = [: 1 :], callback position 0 fails because the result violates kept(1, [: 1 :], 0, 0). Native test kept returned false. Native call produced 0.
  [1]
  $ change window.ml 'let together pool ~jobs ~grain n xs =
  >   Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length xs)
  >     (fun i -> if i < Iarray.length xs - n then 0 else clean (Iarray.get xs i))
  > [@@vox.requires keep_count]
  > [@@vox.ensures_each kept]
  > ' '' | change - 'xs
  > [@@vox.requires keep_count]' 'xs
  > ' > mistake.ml
  $ vox diagnose mistake.ml --run
  mistake.ml:20:12: V110 recent with n = (-max_int), xs = [: 0 :], callback position 0 fails because 1 - (-max_int) wraps to min_int. Native call produced 0.
  [1]
  $ change window.ml 'let together pool ~jobs ~grain n xs =
  >   Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length xs)
  >     (fun i -> if i < Iarray.length xs - n then 0 else clean (Iarray.get xs i))
  > [@@vox.requires keep_count]
  > [@@vox.ensures_each kept]
  > ' '' | change - 'clean x = max' 'clean x = min' > mistake.ml
  $ vox diagnose mistake.ml --run
  mistake.ml:10:16: V110 clamp with xs = [: 1 :], callback position 0 fails because the result violates nonnegative([: 1 :], 0, 0). Native test nonnegative returned false. Native call produced 0.
  [1]
  $ cat > mistake.ml <<'EOF'
  > let f (xs : int iarray) = Iarray.init (Iarray.length xs) (fun i -> Iarray.get xs (i + 1))
  > EOF
  $ vox diagnose mistake.ml --run
  mistake.ml:1:68: V110 f with xs = [: 0 :], callback position 0 fails because index 1 is outside an array of length 1. Sequential publication stops at position 0. Native call produced Invalid_argument "index out of bounds".
  [1]
  $ check window.ml
  Both AnTT kernels checked 8 claims and 24 scheduler claims without axioms.
  window.ml
       1  keep_count  safety by Vox
       3  clean  safety by Vox
       5  nonnegative  safety by Vox
      10  clamp  contract by Vox
      13  kept  safety by Vox
      18  recent  contract by Vox
      24  positions  contract by Vox
      30  together  contract by Vox
  together checks ~jobs then ~grain and rejects nonpositive values.
  together requires pool on its owning coordinator inside with_pool with no other active batch.
  clamp ensures_each nonnegative
  recent requires keep_count ensures_each kept
  positions requires keep_count ensures_each kept
  together requires keep_count ensures_each kept
  $ run main window.ml
  0 11 35 0 8
  0 0 35 0 8
  0 0 35 0 8
  0 0 35 0 8
  $ cp tests/native.ml native.ml
  $ run native window.ml
  72 direct pairs and 1152 pooled windows passed
