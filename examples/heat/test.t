Prove both schedule checks and exercise their native order on empty arrays.

  $ . ../test.sh
  $ check heat.ml
  Both AnTT kernels checked 6 claims and 30 scheduler claims without axioms.
  heat.ml
       1  marked  safety by Vox
       5  scan  contract by Vox
      17  fixed  contract by Vox
      29  tiles  contract by Vox
      41  items  contract by Vox
      46  direct  contract by Vox
  scan checks ~grain then ~jobs and rejects nonpositive values.
  scan requires pool on its owning coordinator inside with_pool with no other active batch.
  fixed requires pool on its owning coordinator inside with_pool with no other active batch.
  tiles checks ~grain and rejects nonpositive values.
  items checks ~jobs then ~grain and rejects nonpositive values.
  scan ensures_each marked
  fixed ensures_each marked
  tiles ensures_each marked
  items ensures_each marked
  direct ensures_each marked
  $ run main heat.ml
  1
  3
  scan invalid parallel range
  items invalid parallelism
  $ cp tests/native.ml native.ml
  $ run native heat.ml
  896 schedules passed
  $ cat > changed.ml <<'EOF'
  > let marked (limit : int) values i hot =
  >   0 <= i && i < Iarray.length values &&
  >   hot = (Iarray.get values i > limit)
  > 
  > let scan pool ~jobs ~grain (limit : int) values =
  >   let mask = Array.make (Iarray.length values) false in
  >   let _ =
  >     Aurox.Scheduler.map ~pool ~jobs:grain ~grain:jobs (Iarray.length values)
  >       (fun lo hi ->
  >         for i = lo to hi - 1 do
  >           mask.(i) <- Iarray.get values i > limit
  >         done)
  >   in
  >   Iarray.of_array mask
  > [@@vox.ensures_each marked]
  > EOF
  $ check changed.ml
  changed.ml:8:37: V201 pass each labelled ~jobs or ~grain parameter directly to its own setting after any pool and before the data, without capturing it
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ edit changed.ml 'grain ~grain:jobs' '8 ~grain'
  $ check changed.ml
  changed.ml:5:1: V201 pass each labelled ~jobs or ~grain parameter directly to its own setting after any pool and before the data, without capturing it
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ restore changed.ml
  $ edit changed.ml ':grain ~grain:jobs' ' ~grain'
  $ edit changed.ml 'values) false' 'values) (jobs = 2)'
  $ check changed.ml
  changed.ml:6:48: V201 initialize the private array with a literal or an argument
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ restore changed.ml
  $ edit changed.ml ' Iarray.get values i > limit' ' Iarray.get values i > jobs'
  $ edit changed.ml ':grain ~grain:jobs' ' ~grain'
  $ check changed.ml
  changed.ml:11:45: V201 pass each labelled ~jobs or ~grain parameter directly to its own setting after any pool and before the data, without capturing it
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ restore changed.ml
  $ edit changed.ml '   mask.(i' '   mask.(lo'
  $ edit changed.ml ':grain ~grain:jobs' ' ~grain'
  $ check changed.ml
  changed.ml:11:17: V201 use the loop index as the destination
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ restore changed.ml
  $ edit changed.ml ' Iarray.get values i' ' Iarray.get values (i + 1)'
  $ edit changed.ml 'grain ~grain:jobs' '4 ~grain'
  $ edit changed.ml 'pool ~jobs ~' 'pool ~'
  $ vox diagnose changed.ml --run
  changed.ml:11:23: V110 scan with ~grain:1, limit = 0, values = [: 0 :], output slot 0 in range [0, 1) fails because index 1 is outside an array of length 1. The first failing range contains slot 0. No copy is returned. Native call produced Invalid_argument "index out of bounds".
  [1]
  $ restore changed.ml
  $ edit changed.ml ' Iarray.get values i' ' Iarray.get values (i + 1)'
  $ edit changed.ml ':grain ~grain:jobs' ' ~grain:3'
  $ edit changed.ml 'jobs ~grain ' 'jobs '
  $ vox diagnose changed.ml --run
  changed.ml:11:23: V110 scan with ~jobs:2, limit = 0, values = [: 0 :], output slot 0 in range [0, 1) fails because index 1 is outside an array of length 1. The first failing range contains slot 0. No copy is returned. Native call produced Invalid_argument "index out of bounds".
  [1]
  $ cat > alive.ml <<'EOF'
  > let all ~jobs (xs : int iarray) =
  >   let out = Array.make (Iarray.length xs) false in
  >   let _ = Aurox.Scheduler.map ~jobs ~grain:7 (Iarray.length xs)
  >     (fun lo hi -> for i = lo to hi - 1 do out.(i) <- true done) in
  >   Iarray.of_array out
  > [@@vox.check]
  > EOF
  $ vox model alive.ml --goal all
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
  --   Parallel.AllSlices (all lo₀ hi₀ p₀) lo₀ hi₀ (Direct.each (λ b. b ≡ true))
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
  --   Parallel.AllSlices (all lo₀ hi₀ p₀) lo₀ hi₀ (Direct.each (λ b. b ≡ true))
  -- finish_all lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ =
  --   Parallel.allSlices (all lo₀ hi₀ p₀) lo₀ hi₀ (Direct.each (λ b. b ≡ true)) h₂ h₈ (Machine.before h₉ h₆)
  proof_all : Code.Goal_all
  proof_all lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ = 
    Code.finish_all lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ (λ i live. ?)
  $ cat > alive.antt <<'EOF'
  > proof_all : Code.Goal_all
  > proof_all lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ =
  >   Code.finish_all lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ (λ i live. ?)
  > EOF
  $ check alive.ml
  alive.antt:3:93: V302 Unfinished AnTT goal ? in `proof_all`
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
    ⊢ ((vox.Code.all lo₀ hi₀ p₀).1 i).0 (vox.Code.Direct.each (λ b. b ≡ true) i)  (computed: true ≡ true)
      (to paste this, add: from std.Bool use true; from std.Int use negsuc, pos, pred_ℤ, suc_ℤ, ℤ; from std.Path use ◌≡◌)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ cat > alive.antt <<'EOF'
  > from std.Path use refl
  > 
  > proof_all : Code.Goal_all
  > proof_all lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ =
  >   Code.finish_all lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ (λ i live. refl)
  > EOF
  $ check alive.ml
  Both AnTT kernels checked 1 claim and 30 scheduler claims without axioms.
  alive.ml
       1  all  exact goal proof_all in alive.antt:3
  all checks ~jobs and rejects nonpositive values.
