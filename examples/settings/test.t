Check the two labelled scheduler slots, signed inputs and a live native replay.

  $ . ../test.sh
  $ edit decoder.ml 'init ~jobs ~grain' 'init ~jobs:grain ~grain:jobs'
  $ check decoder.ml
  decoder.ml:19:29: V201 pass each labelled ~jobs or ~grain parameter directly to its own setting after any pool and before the data, without capturing it
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ restore decoder.ml
  $ edit decoder.ml 'init ~jobs' 'init ~jobs:8'
  $ check decoder.ml
  decoder.mli:6:1: V201 expected the full implementation type of decode_batch without specialization
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ restore decoder.ml
  $ edit decoder.ml '~pool ~jobs ~grain' '~pool ~jobs ~grain:jobs'
  $ check decoder.ml
  decoder.mli:7:1: V201 expected the full implementation type of audit without specialization
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ restore decoder.ml
  $ edit decoder.ml '(fun i -> decode' '(fun i -> let _ = grain in decode'
  $ check decoder.ml
  decoder.ml:20:23: V201 pass each labelled ~jobs or ~grain parameter directly to its own setting after any pool and before the data, without capturing it
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ cat > bad.ml <<'EOF'
  > let bad pool ~jobs ~grain xs =
  >   Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length xs)
  >     (fun i -> Iarray.get xs i + 1)
  > EOF
  $ vox diagnose bad.ml --run
  bad.ml:3:15: V110 bad with ~jobs:2 ~grain:1, xs = [: max_int :], callback position 0 fails because max_int + 1 wraps to min_int. Native call produced -4611686018427387904.
  [1]
  $ restore decoder.ml
  $ check decoder.ml
  Both AnTT kernels checked 3 claims and 24 scheduler claims without axioms.
  decoder.ml
       4  decode  no direct claim
      10  encode  no direct claim
      16  lossless  property by Vox
      18  decode_batch  safety by Vox
      22  audit  property by Vox
  decode_batch checks ~jobs then ~grain and rejects nonpositive values.
  audit checks ~jobs then ~grain and rejects nonpositive values.
  audit requires pool on its owning coordinator inside with_pool with no other active batch.
  $ vox model decoder.ml --goal decode_batch --cases 0
  -- abbrev pub Goal_decode_batch : Type 0
  -- Goal_decode_batch =
  --   (lo₀ : ℤ) →
  --   (hi₀ : ℤ) →
  --   Machine.Le lo₀ (pred_ℤ (pos₀ zero₀)) →
  --   Machine.Le (suc_ℤ (pos₀ zero₀)) hi₀ →
  --   (cap₀ : ℤ) →
  --   Machine.Le (pos₀ zero₀) cap₀ →
  --   Machine.Le cap₀ hi₀ →
  --   (p₀ : (Machine.Buffer code)) →
  --   Machine.Le (pos₀ zero₀) p₀.0 →
  --   Machine.Le p₀.0 cap₀ →
  --   Parallel.AllSettings (decode_batch lo₀ hi₀ p₀) (Parallel.maps (decode) p₀)
  -- 
  -- pub finish_decode_batch : (lo₀ : ℤ) →
  --   (hi₀ : ℤ) →
  --   Machine.Le lo₀ (pred_ℤ (pos₀ zero₀)) →
  --   Machine.Le (suc_ℤ (pos₀ zero₀)) hi₀ →
  --   (cap₀ : ℤ) →
  --   Machine.Le (pos₀ zero₀) cap₀ →
  --   Machine.Le cap₀ hi₀ →
  --   (p₀ : (Machine.Buffer code)) →
  --   Machine.Le (pos₀ zero₀) p₀.0 →
  --   Machine.Le p₀.0 cap₀ →
  --   Parallel.Worker (decode_batch lo₀ hi₀ p₀) (Parallel.maps (decode) p₀) →
  --   Parallel.AllSettings (decode_batch lo₀ hi₀ p₀) (Parallel.maps (decode) p₀)
  -- finish_decode_batch lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ =
  --   Parallel.everySetting (decode_batch lo₀ hi₀ p₀) (Parallel.maps (decode) p₀) h₈
  proof_decode_batch : Code.Goal_decode_batch
  proof_decode_batch lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ = 
    Code.finish_decode_batch lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ (λ i live. ?)
  $ vox model decoder.ml --goal audit --cases 0
  -- abbrev pub Goal_audit : Type 0
  -- Goal_audit =
  --   (lo₀ : ℤ) →
  --   (hi₀ : ℤ) →
  --   Machine.Le lo₀ (pred_ℤ (pos₀ zero₀)) →
  --   Machine.Le (suc_ℤ (pos₀ zero₀)) hi₀ →
  --   (cap₀ : ℤ) →
  --   Machine.Le (pos₀ zero₀) cap₀ →
  --   Machine.Le cap₀ hi₀ →
  --   (p₀ : (Machine.Buffer code)) →
  --   Machine.Le (pos₀ zero₀) p₀.0 →
  --   Machine.Le p₀.0 cap₀ →
  --   Parallel.AllSettings (audit lo₀ hi₀ p₀) (Parallel.result (λ b. b ≡ true) ⊥)
  -- 
  -- pub finish_audit : (lo₀ : ℤ) →
  --   (hi₀ : ℤ) →
  --   Machine.Le lo₀ (pred_ℤ (pos₀ zero₀)) →
  --   Machine.Le (suc_ℤ (pos₀ zero₀)) hi₀ →
  --   (cap₀ : ℤ) →
  --   Machine.Le (pos₀ zero₀) cap₀ →
  --   Machine.Le cap₀ hi₀ →
  --   (p₀ : (Machine.Buffer code)) →
  --   Machine.Le (pos₀ zero₀) p₀.0 →
  --   Machine.Le p₀.0 cap₀ →
  --   Parallel.Worker (audit lo₀ hi₀ p₀) (Parallel.result (λ b. b ≡ true) ⊥) →
  --   Parallel.AllSettings (audit lo₀ hi₀ p₀) (Parallel.result (λ b. b ≡ true) ⊥)
  -- finish_audit lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ =
  --   Parallel.everySetting (audit lo₀ hi₀ p₀) (Parallel.result (λ b. b ≡ true) ⊥) h₈
  proof_audit : Code.Goal_audit
  proof_audit lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ = 
    Code.finish_audit lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ (λ i live. ?)
  $ run main decoder.ml
  1 - 0 ?
  $ cp tests/native.ml native.ml
  $ run native decoder.ml
  270 admissible and 378 rejected configurations, fresh and pooled
