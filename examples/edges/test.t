Compare a loop with a map and two parallel schedules, including native witnesses.

  $ . ../test.sh
  $ check edges.ml
  Both AnTT kernels checked 4 claims and 30 scheduler claims without axioms.
  edges.ml
       1  direct  safety by Vox
       4  serial  contract by Vox
      13  fresh  contract by Vox
      24  reuse  contract by Vox
  reuse checks ~grain then ~jobs and rejects nonpositive values.
  reuse requires pool on its owning coordinator inside with_pool with no other active batch.
  serial same_as direct
  fresh same_as direct
  reuse same_as serial
  $ run main edges.ml
  1
  4
  5
  $ cp tests/native.ml native.ml
  $ run native edges.ml
  1152 schedules passed
  $ edit edges.mli '[@@vox.same_as serial]' ''
  $ check edges.ml
  edges.ml:33:1: V301 declare the same [@@vox.same_as serial] in edges.mli
  [1]
  $ restore edges.mli
  $ edit edges.mli 'same_as serial' 'same_as direct'
  $ check edges.ml
  edges.ml:33:1: V301 declare the same [@@vox.same_as serial] in edges.mli
  [1]
  $ cat > wrong.ml <<'EOF'
  > let direct (xs : int iarray) =
  >   Iarray.mapi (fun i x -> i > 0 && x > Iarray.get xs (i - 1)) xs
  > 
  > let fresh (xs : int iarray) =
  >   let out = Array.make (Iarray.length xs) false in
  >   let _ = Aurox.Scheduler.map ~jobs:8 ~grain:3 (Iarray.length xs)
  >     (fun lo hi ->
  >       for i = lo to hi - 1 do
  >         if i = 0 || i = 3 then out.(i) <- false
  >         else out.(i) <- Iarray.get xs (i - 1) < Iarray.get xs i
  >       done) in
  >   Iarray.of_array out
  > [@@vox.same_as direct]
  > 
  > EOF
  $ vox diagnose wrong.ml --run
  wrong.ml:5:3: V110 fresh with xs = [: 0; 0; -1; 0 :], output slot 3 in range [3, 4) fails because it returned false where direct returned true. Native replay confirmed the first difference at position 3.
  [1]
  $ vox diagnose wrong.ml --max-elements 17 --run
  wrong.ml:5:3: V110 fresh with xs = [: 0; 0; -1; 0 :], output slot 3 in range [3, 4) fails because it returned false where direct returned true. Native replay confirmed the first difference at position 3.
  [1]
  $ cat > wrong.ml <<'EOF'
  > let direct (xs : int iarray) =
  >   Iarray.mapi (fun i x -> i > 0 && x > Iarray.get xs (i - 1)) xs
  > 
  > let serial (xs : int iarray) =
  >   let out = Array.make (Iarray.length xs) false in
  >   for i = 0 to Iarray.length xs - 1 do
  >     if i = 0 then out.(i) <- false
  >     else out.(i) <- Iarray.get xs (i - 1) < Iarray.get xs i
  >   done;
  >   Iarray.of_array out
  > [@@vox.same_as direct]
  > 
  > let reuse pool ~jobs ~grain (xs : int iarray) =
  >   let out = Array.make (Iarray.length xs) false in
  >   let _ = Aurox.Scheduler.map ~pool ~jobs ~grain (Iarray.length xs)
  >     (fun lo hi ->
  >       for i = lo to hi - 1 do
  >         if i = 0 then out.(i) <- false
  >         else out.(i) <- Iarray.get xs (i - 1) <= Iarray.get xs i
  >       done) in
  >   Iarray.of_array out
  > [@@vox.same_as serial]
  > EOF
  $ vox diagnose wrong.ml --run
  wrong.ml:14:3: V110 reuse with ~jobs:2 ~grain:1, xs = [: 0; 0 :], output slot 1 in range [1, 2) fails because it returned true where serial returned false. Native replay confirmed the first difference at position 1.
  [1]
  $ vox diagnose wrong.ml --max-elements 11 --run
  wrong.ml:14:3: V110 reuse with ~jobs:2 ~grain:1, xs = [: 0; 0 :], output slot 1 in range [1, 2) fails because it returned true where serial returned false. Native replay confirmed the first difference at position 1.
  [1]
  $ cat > wrong.ml <<'EOF'
  > let direct (xs : int iarray) = Iarray.map (fun _ -> false) xs
  > 
  > let fresh (xs : int iarray) =
  >   let out = Array.make (Iarray.length xs) false in
  >   let _ = Aurox.Scheduler.map ~jobs:8 ~grain:3 (Iarray.length xs)
  >     (fun lo hi ->
  >       for i = lo to hi - 1 do
  >         if i = 4 then out.(i) <- true
  >         else out.(i) <- i = 0
  >       done) in
  >   Iarray.of_array out
  > [@@vox.same_as direct]
  > EOF
  $ vox diagnose wrong.ml --run
  wrong.ml:4:3: V110 fresh with xs = [: 0; 0; 0; 0; 0 :], output slot 4 in range [3, 5) fails because it returned true where direct returned false. Native outputs first differ at position 0 in range [0, 3). direct returned false and fresh returned true.
  [1]
  $ cat > flags.ml <<'EOF'
  > let direct (xs : int iarray) = Iarray.init (Iarray.length xs) (fun _ -> true)
  > 
  > let split pool ~jobs ~grain (xs : int iarray) =
  >   let out = Array.make (Iarray.length xs) false in
  >   let _ = Aurox.Scheduler.map ~pool ~jobs ~grain (Iarray.length xs)
  >     (fun lo hi -> for i = lo to hi - 1 do out.(i) <- true done) in
  >   Iarray.of_array out
  > [@@vox.same_as direct]
  > EOF
  $ vox model flags.ml --goal split
  -- abbrev pub Goal_split : Type 0
  -- Goal_split =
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
  --   Reference.AllSlices (split lo₀ hi₀ p₀) (direct lo₀ hi₀ p₀) lo₀ hi₀ (λ _. Unit {0})
  -- 
  -- pub finish_split : (lo₀ : ℤ) →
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
  --   Direct.Safe (split lo₀ hi₀ p₀) (Reference.agrees (direct lo₀ hi₀ p₀) (λ _. Unit {0})) →
  --   Reference.AllSlices (split lo₀ hi₀ p₀) (direct lo₀ hi₀ p₀) lo₀ hi₀ (λ _. Unit {0})
  -- finish_split lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ =
  --   Reference.allSlices (split lo₀ hi₀ p₀) (direct lo₀ hi₀ p₀) lo₀ hi₀ (λ _. Unit {0}) refl h₂ h₈ (Machine.before h₉ h₆)
  proof_split : Code.Goal_split
  proof_split lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ = 
    Code.finish_split lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ (λ i live. ?)
  $ cat > flags.antt <<'EOF'
  > proof_split : Code.Goal_split
  > proof_split lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ =
  >   Code.finish_split lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ (λ i live. ?)
  > EOF
  $ check flags.ml
  flags.antt:3:95: V302 Unfinished AnTT goal ? in `proof_split`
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
      live : vox.Code.Machine.Index (vox.Code.split lo₀ hi₀ p₀).0 i  (computed: vox.Code.Machine.Index p₀.0 i)
    ⊢ ((vox.Code.split lo₀ hi₀ p₀).1 i).0 (vox.Code.Reference.agrees (vox.Code.direct lo₀ hi₀ p₀) (λ x. Unit {0}) i)  (computed: Unit {0} × true ≡ true)
      (to paste this, add: from std.Bool use true; from std.Int use negsuc, pos, pred_ℤ, suc_ℤ, ℤ; from std.Path use ◌≡◌)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ cat > flags.antt <<'EOF'
  > from std.Path use refl
  > 
  > proof_split : Code.Goal_split
  > proof_split lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ =
  >   Code.finish_split lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ (λ i live. (tt, refl))
  > EOF
  $ check flags.ml
  Both AnTT kernels checked 2 claims and 30 scheduler claims without axioms.
  flags.ml
       1  direct  safety by Vox
       3  split  exact goal proof_split in flags.antt:3
  split checks ~grain then ~jobs and rejects nonpositive values.
  split requires pool on its owning coordinator inside with_pool with no other active batch.
  split same_as direct
  $ edit flags.ml ' _ -> true' ' _ -> false'
  $ check flags.ml
  flags.antt:5:100: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `proof_split`: expected type `((vox.Code.direct lo₀ hi₀ p₀).1 i).0 (λ y. y ≡ true)`, but this has type `false ≡ false`
    computed as far as they go, the two types are `Path Bool false true` (expected) and `Path Bool false false` (found)
    (to paste this, add: from std.Bool use Bool, false, true; from std.Path use ◌≡◌)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ restore flags.ml
  $ edit flags.ml 'i) <- true' 'i) <- false'
  $ check flags.ml
  flags.antt:5:100: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `proof_split`: expected type `((vox.Code.direct lo₀ hi₀ p₀).1 i).0 (λ y. y ≡ false)`, but this has type `true ≡ true`
    computed as far as they go, the two types are `Path Bool true false` (expected) and `Path Bool true true` (found)
    (to paste this, add: from std.Bool use Bool, false, true; from std.Path use ◌≡◌)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
