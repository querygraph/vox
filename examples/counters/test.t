Check the actual input validator before reporting a failing worker.

  $ . ../test.sh
  $ check counters.ml
  Both AnTT kernels checked 5 claims and 24 scheduler claims without axioms.
  counters.ml
       1  usable  safety by Vox
       3  increment  contract by Vox
       6  batch  contract by Vox
      12  present  safety by Vox
      15  extract  contract by Vox
  batch checks ~jobs then ~grain and rejects nonpositive values.
  batch requires pool on its owning coordinator inside with_pool with no other active batch.
  increment requires usable
  batch requires usable same_as increment
  extract requires present
  $ run main counters.ml
  4 2 5
  would overflow
  7 8
  missing counter
  $ cp tests/native.ml native.ml
  $ run native counters.ml
  880 guarded batches passed
  $ edit counters.mli ': int iarray -> int iarray
  >   [@@vox.requires usable]' ': int iarray -> int iarray
  >   '
  $ check counters.ml
  counters.ml:4:1: V301 declare the same [@@vox.requires usable] in counters.mli
  [1]
  $ change counters.ml 'fun x -> x <' 'fun x -> x <=' > wrong.ml
  $ vox diagnose wrong.ml --run
  wrong.ml:3:45: V110 increment with a = [: max_int :], callback position 0 fails because max_int + 1 wraps to min_int. Native usable accepted the entire input. Native call produced -4611686018427387904.
  [1]
  $ vox diagnose wrong.ml --max-elements 1 --run
  wrong.ml:3:45: V110 increment with a = [: max_int :], callback position 0 fails because max_int + 1 wraps to min_int. Native replay needs 4 elements. Raise --max-elements to run it.
  [1]
  $ change counters.ml 'get a i + 1' 'get a i + 2' > wrong.ml
  $ vox diagnose wrong.ml --run
  wrong.ml:8:15: V110 batch with ~jobs:2 ~grain:1, a = [: 4611686018427387902 :], callback position 0 fails because 4611686018427387902 + 2 wraps to min_int. Native usable accepted the entire input. Native call produced -4611686018427387904.
  [1]
  $ change counters.ml 'Option.is_some' 'Option.is_none' > wrong.ml
  $ vox diagnose wrong.ml --run
  wrong.ml:16:24: V110 extract with a = [: None :], callback position 0 fails because Option.get receives None. Native present accepted the entire input. Sequential publication stops at position 0. Native call produced Invalid_argument "option is None".
  [1]
  $ change counters.ml '= Iarray.for_all' '= Iarray.exists' > wrong.ml
  $ check wrong.ml
  wrong.ml:4:1: V301 increment requires usable. Use Iarray.for_all as the precondition of an array worker.
  [1]
  $ cat > wrong.ml <<'EOF'
  > let checked (_ : int iarray) (b : int iarray) =
  >   Iarray.for_all (fun n -> n < max_int) b
  > let increment a (b : int iarray) = Iarray.map succ a [@@vox.requires checked]
  > EOF
  $ check wrong.ml
  wrong.ml:3:54: V301 increment requires checked. Use the same input array for both lengths.
  [1]
  $ cat > flags.ml <<'EOF'
  > let visible (a : int iarray) = Iarray.for_all (fun _ -> true) a
  > let mark (a : int iarray) = Iarray.map (fun _ -> true) a
  > [@@vox.requires visible]
  > [@@vox.check]
  > EOF
  $ vox model flags.ml --goal mark
  -- abbrev pub Goal_mark : Type 0
  -- Goal_mark =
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
  --   Guard.given (visible lo₀ hi₀ p₀) (Direct.Verified (mark lo₀ hi₀ p₀) (Direct.each (λ b. b ≡ true)))
  -- 
  -- pub finish_mark : (lo₀ : ℤ) →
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
  --   Guard.Cases (visible lo₀ hi₀ p₀).1 (Guard.at (mark lo₀ hi₀ p₀).1 (Direct.each (λ b. b ≡ true))) →
  --   Guard.given (visible lo₀ hi₀ p₀) (Direct.Verified (mark lo₀ hi₀ p₀) (Direct.each (λ b. b ≡ true)))
  -- finish_mark lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ =
  --   Guard.prove (visible lo₀ hi₀ p₀).1 (Guard.at (mark lo₀ hi₀ p₀).1 (Direct.each (λ b. b ≡ true))) (Direct.Verified (mark lo₀ hi₀ p₀) (Direct.each (λ b. b ≡ true))) (Direct.verify (mark lo₀ hi₀ p₀) (Direct.each (λ b. b ≡ true)) h₈) h₈
  proof_mark : Code.Goal_mark
  proof_mark lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ = 
    Code.finish_mark lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ (λ i live. ?)
  $ cat > flags.antt <<'EOF'
  > proof_mark : Code.Goal_mark
  > proof_mark lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ =
  >   Code.finish_mark lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ (λ i live. ?)
  > EOF
  $ check flags.ml
  flags.antt:3:94: V302 Unfinished AnTT goal ? in `proof_mark`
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
      live : vox.Code.Machine.Index (vox.Code.visible lo₀ hi₀ p₀).1.0 i  (computed: vox.Code.Machine.Index p₀.0 i)
    ⊢   (   (   (x : ℕ)
              × pos 0 +ℤ pos x ≡ i )
          × ( (x : ℕ)
          × suc_ℤ i +ℤ pos x ≡ p₀.0 ))
      × ( vox.Code.Machine.Index p₀.0 i →
              (   (   (x : ℕ)
                    × pos 0 +ℤ pos x ≡ i )
                × ( (x : ℕ)
                × suc_ℤ i +ℤ pos x ≡ p₀.0 ))
            × ( vox.Code.Machine.Index p₀.0 i →
                  true ≡ true ))
      (computed from: ((vox.Code.visible lo₀ hi₀ p₀).1.1 i).0 (λ b. cond b (vox.Code.Guard.at (vox.Code.mark lo₀ hi₀ p₀).1 (vox.Code.Direct.each (…)) i) (Unit {0})))
      (to paste this, add: from std.Bool use cond, true; from std.Int use negsuc, pos, pred_ℤ, suc_ℤ, ℤ, ◌+ℤ◌; from std.Nat use ℕ; from std.Path use ◌≡◌)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ cat > flags.antt <<'EOF'
  > from std.Path use refl
  > 
  > proof_mark : Code.Goal_mark
  > proof_mark lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ =
  >   Code.finish_mark lo₀ hi₀ h₂ h₃ cap₀ h₅ h₆ p₀ h₈ h₉ h₁₀ (λ i live. (live, λ _. (live, λ _. refl)))
  > EOF
  $ check flags.ml
  Both AnTT kernels checked 2 claims without axioms.
  flags.ml
       1  visible  safety by Vox
       2  mark  exact goal proof_mark in flags.antt:3
  mark requires visible
  $ edit flags.ml 'for_all (fun _ -> true' 'for_all (fun _ -> false'
  $ check flags.ml
  flags.antt:5:107: V302 ExpectedRecord: in `proof_mark`: `Unit {0}` is a declared record, built with `record { … }`, not a tuple
    long terms are shown computed here, as a hole's goal is
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ restore flags.ml
  $ edit flags.ml 'map (fun _ -> true' 'map (fun _ -> false'
  $ check flags.ml
  flags.antt:5:120: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `proof_mark`: expected type `(vox.Code.Checked.value false).0 (vox.Code.Direct.each {A = Bool} (λ b. b ≡ true) i)`, but this has type `false ≡ false`
    computed as far as they go, the two types are `Path Bool false true` (expected) and `Path Bool false false` (found)
    (to paste this, add: from std.Bool use Bool, false, true; from std.Path use ◌≡◌)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ cat > exact.ml <<'EOF'
  > let present (xs : int option iarray) =
  >   Iarray.for_all (fun x -> Option.is_some x) xs
  > 
  > let original (xs : int option iarray) i v =
  >   0 <= i && i < Iarray.length xs &&
  >   match Iarray.get xs i with None -> false | Some n -> n = v
  > 
  > let copy (xs : int option iarray) =
  >   Iarray.map (fun x -> Option.get x) xs
  > [@@vox.requires present]
  > [@@vox.ensures_each original]
  > EOF
  $ check exact.ml
  Both AnTT kernels checked 3 claims without axioms.
  exact.ml
       1  present  safety by Vox
       4  original  safety by Vox
       8  copy  contract by Vox
  copy requires present ensures_each original
