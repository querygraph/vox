Verify new and reused workers, the explicit ownership boundary and exact goals.

  $ . ../test.sh
  $ cat > bad.ml <<'EOF'
  > let add xs pool =
  >   Aurox.Parallel.init ~pool ~jobs:4 ~grain:8 (Iarray.length xs)
  >     (fun i -> Iarray.get xs i + 1)
  > EOF
  $ check bad.ml
  bad.ml:1:1: V201 pass a single first pool parameter directly as ~pool to Parallel.init or Scheduler.map, or as the first argument of a guarded parallel call
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ cat > bad.ml <<'EOF'
  > let add pool xs =
  >   Aurox.Parallel.init ~pool ~jobs:4 ~grain:8 (Iarray.length xs)
  >     (fun i -> let _ = pool in Iarray.get xs i + 1)
  > EOF
  $ check bad.ml
  bad.ml:2:3: V201 pass a single first pool parameter directly as ~pool to Parallel.init or Scheduler.map, or as the first argument of a guarded parallel call
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ cat > bad.ml <<'EOF'
  > let add pool xs =
  >   Aurox.Parallel.init ~pool:(let p = pool in p) ~jobs:4 ~grain:8 (Iarray.length xs)
  >     (fun i -> Iarray.get xs i + 1)
  > EOF
  $ check bad.ml
  bad.ml:2:29: V201 pass a single first pool parameter directly as ~pool to Parallel.init or Scheduler.map, or as the first argument of a guarded parallel call
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ edit bad.ml ':(let p = pool in p)' ''
  $ vox diagnose bad.ml --run
  bad.ml:3:15: V110 add with xs = [: max_int :], callback position 0 fails because max_int + 1 wraps to min_int. Native call produced -4611686018427387904.
  [1]
  $ hide batches.antt
  $ check batches.ml
  Both AnTT kernels checked 6 claims and 24 scheduler claims without axioms.
  batches.ml
       1  bump  safety by Vox
       5  batch  safety by Vox
       9  repeat  safety by Vox
      13  correct  property by Vox
      21  verify_batch  property by Vox
      29  require  safety by Vox
  repeat requires pool on its owning coordinator inside with_pool with no other active batch.
  verify_batch requires pool on its owning coordinator inside with_pool with no other active batch.
  require requires pool on its owning coordinator inside with_pool with no other active batch.
  $ vox model batches.ml --goal batch
  -- abbrev pub Goal_batch : Type 0
  -- Goal_batch =
  --   (lo₀ : ℤ) →
  --   (hi₀ : ℤ) →
  --   Machine.Le lo₀ (pred_ℤ (pos₀ zero₀)) →
  --   Machine.Le (suc_ℤ (pos₀ zero₀)) hi₀ →
  --   (cap₀ : ℤ) →
  --   Machine.Le (pos₀ zero₀) cap₀ →
  --   Machine.Le cap₀ hi₀ →
  --   (p₀ : (Machine.Buffer (Option ℤ))) →
  --   Machine.Le (pos₀ zero₀) p₀.0 →
  --   Machine.Le p₀.0 cap₀ →
  --   ((j : ℤ) (w : Machine.Index p₀.0 j) → Choice.valid lo₀ hi₀ (p₀.1 j w)) →
  --   Parallel.Verified (batch lo₀ hi₀ p₀) (Parallel.result (Choice.valid lo₀ hi₀) ⊥)
  -- 
  -- pub finish_batch : (lo₀ : ℤ) →
  --   (hi₀ : ℤ) →
  --   Machine.Le lo₀ (pred_ℤ (pos₀ zero₀)) →
  --   Machine.Le (suc_ℤ (pos₀ zero₀)) hi₀ →
  --   (cap₀ : ℤ) →
  --   Machine.Le (pos₀ zero₀) cap₀ →
  --   Machine.Le cap₀ hi₀ →
  --   (p₀ : (Machine.Buffer (Option ℤ))) →
  --   Machine.Le (pos₀ zero₀) p₀.0 →
  --   Machine.Le p₀.0 cap₀ →
  --   ((j : ℤ) (w : Machine.Index p₀.0 j) → Choice.valid lo₀ hi₀ (p₀.1 j w)) →
  --   Parallel.Safe (batch lo₀ hi₀ p₀) (Parallel.result (Choice.valid lo₀ hi₀) ⊥) →
  --   Parallel.Verified (batch lo₀ hi₀ p₀) (Parallel.result (Choice.valid lo₀ hi₀) ⊥)
  -- finish_batch lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ =
  --   Parallel.verify (batch lo₀ hi₀ p₀) (Parallel.result (Choice.valid lo₀ hi₀) ⊥) h₈ (suc-le-suc zero-le) (suc-le-suc zero-le)
  proof_batch : Code.Goal_batch
  proof_batch lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ = 
    Code.finish_batch lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ (λ i live. ?)
  $ vox model batches.ml --goal repeat
  -- abbrev pub Goal_repeat : Type 0
  -- Goal_repeat =
  --   (lo₀ : ℤ) →
  --   (hi₀ : ℤ) →
  --   Machine.Le lo₀ (pred_ℤ (pos₀ zero₀)) →
  --   Machine.Le (suc_ℤ (pos₀ zero₀)) hi₀ →
  --   (cap₀ : ℤ) →
  --   Machine.Le (pos₀ zero₀) cap₀ →
  --   Machine.Le cap₀ hi₀ →
  --   (p₀ : (Machine.Buffer (Option ℤ))) →
  --   Machine.Le (pos₀ zero₀) p₀.0 →
  --   Machine.Le p₀.0 cap₀ →
  --   ((j : ℤ) (w : Machine.Index p₀.0 j) → Choice.valid lo₀ hi₀ (p₀.1 j w)) →
  --   Parallel.Verified (repeat lo₀ hi₀ p₀) (Parallel.result (Choice.valid lo₀ hi₀) ⊥)
  -- 
  -- pub finish_repeat : (lo₀ : ℤ) →
  --   (hi₀ : ℤ) →
  --   Machine.Le lo₀ (pred_ℤ (pos₀ zero₀)) →
  --   Machine.Le (suc_ℤ (pos₀ zero₀)) hi₀ →
  --   (cap₀ : ℤ) →
  --   Machine.Le (pos₀ zero₀) cap₀ →
  --   Machine.Le cap₀ hi₀ →
  --   (p₀ : (Machine.Buffer (Option ℤ))) →
  --   Machine.Le (pos₀ zero₀) p₀.0 →
  --   Machine.Le p₀.0 cap₀ →
  --   ((j : ℤ) (w : Machine.Index p₀.0 j) → Choice.valid lo₀ hi₀ (p₀.1 j w)) →
  --   Parallel.Safe (repeat lo₀ hi₀ p₀) (Parallel.result (Choice.valid lo₀ hi₀) ⊥) →
  --   Parallel.Verified (repeat lo₀ hi₀ p₀) (Parallel.result (Choice.valid lo₀ hi₀) ⊥)
  -- finish_repeat lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ =
  --   Parallel.verify (repeat lo₀ hi₀ p₀) (Parallel.result (Choice.valid lo₀ hi₀) ⊥) h₈ (suc-le-suc zero-le) (suc-le-suc zero-le)
  proof_repeat : Code.Goal_repeat
  proof_repeat lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ = 
    Code.finish_repeat lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ (λ i live. ?)
  $ vox model batches.ml --goal correct
  -- abbrev pub Goal_correct : Type 0
  -- Goal_correct =
  --   (lo₀ : ℤ) →
  --   (hi₀ : ℤ) →
  --   Machine.Le lo₀ (pred_ℤ (pos₀ zero₀)) →
  --   Machine.Le (suc_ℤ (pos₀ zero₀)) hi₀ →
  --   (cap₀ : ℤ) →
  --   Machine.Le (pos₀ zero₀) cap₀ →
  --   Machine.Le cap₀ hi₀ →
  --   (p₀ : (Machine.Buffer (Option ℤ))) →
  --   Machine.Le (pos₀ zero₀) p₀.0 →
  --   Machine.Le p₀.0 cap₀ →
  --   ((j : ℤ) (w : Machine.Index p₀.0 j) → Choice.valid lo₀ hi₀ (p₀.1 j w)) →
  --   Parallel.Verified (correct lo₀ hi₀ p₀) (Parallel.result (λ b. b ≡ true) ⊥)
  -- 
  -- pub finish_correct : (lo₀ : ℤ) →
  --   (hi₀ : ℤ) →
  --   Machine.Le lo₀ (pred_ℤ (pos₀ zero₀)) →
  --   Machine.Le (suc_ℤ (pos₀ zero₀)) hi₀ →
  --   (cap₀ : ℤ) →
  --   Machine.Le (pos₀ zero₀) cap₀ →
  --   Machine.Le cap₀ hi₀ →
  --   (p₀ : (Machine.Buffer (Option ℤ))) →
  --   Machine.Le (pos₀ zero₀) p₀.0 →
  --   Machine.Le p₀.0 cap₀ →
  --   ((j : ℤ) (w : Machine.Index p₀.0 j) → Choice.valid lo₀ hi₀ (p₀.1 j w)) →
  --   Parallel.Safe (correct lo₀ hi₀ p₀) (Parallel.result (λ b. b ≡ true) ⊥) →
  --   Parallel.Verified (correct lo₀ hi₀ p₀) (Parallel.result (λ b. b ≡ true) ⊥)
  -- finish_correct lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ =
  --   Parallel.verify (correct lo₀ hi₀ p₀) (Parallel.result (λ b. b ≡ true) ⊥) h₈ (suc-le-suc zero-le) (suc-le-suc zero-le)
  proof_correct : Code.Goal_correct
  proof_correct lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ = 
    Code.finish_correct lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ (λ i live. ?)
  $ vox model batches.ml --goal verify_batch
  -- abbrev pub Goal_verify_batch : Type 0
  -- Goal_verify_batch =
  --   (lo₀ : ℤ) →
  --   (hi₀ : ℤ) →
  --   Machine.Le lo₀ (pred_ℤ (pos₀ zero₀)) →
  --   Machine.Le (suc_ℤ (pos₀ zero₀)) hi₀ →
  --   (cap₀ : ℤ) →
  --   Machine.Le (pos₀ zero₀) cap₀ →
  --   Machine.Le cap₀ hi₀ →
  --   (p₀ : (Machine.Buffer (Option ℤ))) →
  --   Machine.Le (pos₀ zero₀) p₀.0 →
  --   Machine.Le p₀.0 cap₀ →
  --   ((j : ℤ) (w : Machine.Index p₀.0 j) → Choice.valid lo₀ hi₀ (p₀.1 j w)) →
  --   Parallel.Verified (verify_batch lo₀ hi₀ p₀) (Parallel.result (λ b. b ≡ true) ⊥)
  -- 
  -- pub finish_verify_batch : (lo₀ : ℤ) →
  --   (hi₀ : ℤ) →
  --   Machine.Le lo₀ (pred_ℤ (pos₀ zero₀)) →
  --   Machine.Le (suc_ℤ (pos₀ zero₀)) hi₀ →
  --   (cap₀ : ℤ) →
  --   Machine.Le (pos₀ zero₀) cap₀ →
  --   Machine.Le cap₀ hi₀ →
  --   (p₀ : (Machine.Buffer (Option ℤ))) →
  --   Machine.Le (pos₀ zero₀) p₀.0 →
  --   Machine.Le p₀.0 cap₀ →
  --   ((j : ℤ) (w : Machine.Index p₀.0 j) → Choice.valid lo₀ hi₀ (p₀.1 j w)) →
  --   Parallel.Safe (verify_batch lo₀ hi₀ p₀) (Parallel.result (λ b. b ≡ true) ⊥) →
  --   Parallel.Verified (verify_batch lo₀ hi₀ p₀) (Parallel.result (λ b. b ≡ true) ⊥)
  -- finish_verify_batch lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ =
  --   Parallel.verify (verify_batch lo₀ hi₀ p₀) (Parallel.result (λ b. b ≡ true) ⊥) h₈ (suc-le-suc zero-le) (suc-le-suc zero-le)
  proof_verify_batch : Code.Goal_verify_batch
  proof_verify_batch lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ = 
    Code.finish_verify_batch lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ (λ i live. ?)
  $ restore batches.antt
  $ edit batches.ml 'pool ~jobs:8 ~grain:256 (Iarray.length readings)
  >     (fun i -> bump (Iarray.get readings i))' 'pool ~jobs:8 ~grain:256 (Iarray.length readings)
  >     (fun i -> bump (bump (Iarray.get readings i)))'
  $ check batches.ml
  batches.antt:4:16: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `proof_repeat`: expected type `vox.Code.Goal_repeat`, but this has type `(lo₀ : ℤ) → (hi₀ : ℤ) → vox.Code.Machine.Le lo₀ (pred_ℤ (pos 0)) → vox.Code.Machine.Le (suc_ℤ (pos 0)) hi₀ → (cap₀ : ℤ) → vox.Code.Machine.Le (pos 0) cap₀ → vox.Code.Machine.Le cap₀ hi₀ → (p₀ : vox.Code.Machine.Buffer (Option ℤ)) → vox.Code.Machine.Le (pos 0) p₀.0 → vox.Code.Machine.Le p₀.0 cap₀ → ((j : ℤ) → (w : vox.Code.Machine.Index p₀.0 j) → vox.Code.Choice.valid lo₀ hi₀ (p₀.1 j w)) → vox.Code.Parallel.Verified (vox.Code.batch lo₀ hi₀ p₀) (vox.Code.Parallel.result (vox.Code.Choice.valid lo₀ hi₀) ⊥)`
    computed as far as they go, the first 4096 bytes of the two types are identical
    (to paste this, add: from std.Int use pos, pred_ℤ, suc_ℤ, ℤ; from std.Option use Option)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ restore batches.ml
  $ check batches.ml
  Both AnTT kernels checked 6 claims and 24 scheduler claims without axioms.
  batches.ml
       1  bump  safety by Vox
       5  batch  safety by Vox
       9  repeat  exact goal proof_repeat in batches.antt:3
      13  correct  property by Vox
      21  verify_batch  exact goal proof_verify_batch in batches.antt:6
      29  require  safety by Vox
  repeat requires pool on its owning coordinator inside with_pool with no other active batch.
  verify_batch requires pool on its owning coordinator inside with_pool with no other active batch.
  require requires pool on its owning coordinator inside with_pool with no other active batch.
  $ run main batches.ml
  41, -, -, 0
  42, -, -, 1
  $ cp tests/native.ml native.ml
  $ run native batches.ml
  56 comparisons, 16 ordered errors and 8 recoveries passed
