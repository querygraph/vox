Inspect exact option contracts and run the actual linked objects.

  $ . ../test.sh
  $ vox model lookup.ml --goal step
  -- abbrev pub Goal_step : Type 0
  -- Goal_step =
  --   (lo₀ : ℤ) →
  --   (hi₀ : ℤ) →
  --   Machine.Le lo₀ (pred_ℤ (pos₀ zero₀)) →
  --   Machine.Le (suc_ℤ (pos₀ zero₀)) hi₀ →
  --   (p₀ : (Option ℤ)) →
  --   Choice.valid lo₀ hi₀ p₀ →
  --   step lo₀ hi₀ p₀ (Choice.valid lo₀ hi₀)
  proof_step : Code.Goal_step
  proof_step lo₀ hi₀ h₂ h₃ p₀ h₅ = ?
  $ check lookup.ml
  Both AnTT kernels checked 8 claims without axioms.
  lookup.ml
       1  lookup  safety by Vox, author's law law_lookup in lookup.antt:15
       4  present (private)  safety by Vox
       6  exact  property by Vox
       9  step  exact goal proof_step in lookup.antt:6
      13  advances  property by Vox
      18  next  safety by Vox
      23  safe  property by Vox
  $ edit lookup.antt 'none _ = tt' 'none _ = ?'
  $ check lookup.ml
  lookup.antt:7:31: V302 Unfinished AnTT goal ? in `proof_step`
      lo : ℤ
      hi : ℤ
      _ : vox.Code.Machine.Le lo (pred_ℤ (pos 0))
      _ : vox.Code.Machine.Le (suc_ℤ (pos 0)) hi
      _ : vox.Code.Choice.valid lo hi none
    ⊢ vox.Code.step lo hi none (vox.Code.Choice.valid lo hi)  (computed: Unit {0})
      (to paste this, add: from std.Int use pos, pred_ℤ, suc_ℤ)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ restore lookup.antt
  $ edit lookup.antt 'law_lookup : {A : Type 0} → (lo hi : ℤ) (xs : Buffer A) (i : ℤ) →
  >   (at : Index xs.0 i) →
  >   Code.lookup lo hi xs i (λ answer. answer ≡ some (xs.1 i at))
  > law_lookup lo hi xs i at =
  >   ((λ low.
  >     ((λ high. ((low, high), λ w.
  >        ap (λ x. some x) (sameCell xs i i w at (same i) (same i)))),
  >       λ past. impossible (before at.1 past))),
  >    λ negative. impossible (before negative at.0))
  > ' ''
  $ edit lookup.ml 'Iarray.get xs i' 'Iarray.get xs 0'
  $ check lookup.ml
  lookup.mli:1:44: V301 the signature requires law_lookup in lookup.antt
  [1]
  $ edit lookup.mli ' [@@vox.law]' ''
  $ check lookup.ml
  Both AnTT kernels checked 7 claims without axioms.
  lookup.ml
       1  lookup  safety by Vox
       4  present (private)  safety by Vox
       6  exact  property by Vox
       9  step  exact goal proof_step in lookup.antt:6
      13  advances  property by Vox
      18  next  safety by Vox
      23  safe  property by Vox
  $ restore lookup.antt
  $ restore lookup.mli
  $ check lookup.ml
  lookup.antt:20:18: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `law_lookup`: expected type `vox.Code.Machine.Le (pos 0) (pos 0)`, but this has type `vox.Code.Machine.Le (pos 0) i`
    (to paste this, add: from std.Int use pos)
  lookup.antt:20:23: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `law_lookup`: expected type `vox.Code.Machine.Le (suc_ℤ (pos 0)) xs.0`, but this has type `vox.Code.Machine.Le (suc_ℤ i) xs.0`
    (to paste this, add: from std.Int use pos, suc_ℤ)
  lookup.antt:21:43: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `law_lookup`: expected type `Index xs.0 i`, but this has type `Index xs.0 (pos 0)`
    (to paste this, add: from std.Int use pos)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ check cell.ml
  Both AnTT kernels checked 2 claims without axioms.
  cell.ml
       1  inside  safety by Vox
       3  same  property by Vox
  $ check readings.ml
  Both AnTT kernels checked 4 claims and 12 scheduler claims without axioms.
  readings.ml
       1  bump  safety by Vox
       5  batch  safety by Vox
       9  correct  property by Vox
      18  require  safety by Vox
  $ change cell.ml 'same (xs : int' 'same (xs : bool' | change - ' (xs : int' ' (xs : bool' > bits.ml
  $ check bits.ml
  Both AnTT kernels checked 2 claims without axioms.
  bits.ml
       1  inside  safety by Vox
       3  same  property by Vox
  $ cat > extra.ml <<'EOF'
  > let nothing (_ : int) : 'a option = None
  > let test x = match (nothing x : int option) with None -> true | Some _ -> false
  > [@@vox.check]
  > let pick (x : int option) (y : int option) = match x with None -> y | Some _ -> x
  > let keep x y = match pick x y with
  >   | Some _ -> true
  >   | None -> (match y with Some _ -> false | None -> true)
  > [@@vox.check]
  > EOF
  $ check extra.ml
  Both AnTT kernels checked 4 claims without axioms.
  extra.ml
       1  nothing  safety by Vox
       2  test  property by Vox
       4  pick  safety by Vox
       5  keep  property by Vox
  $ check extra.ml --cases 3
  extra.ml:4:1: V402 machine proof needs more execution paths, raise --cases
  The proof budget ran out. The result is inconclusive.
  [2]
  $ cat > tags.ml <<'EOF'
  > let keep (x : int option option) = x
  > EOF
  $ check tags.ml
  V301 Vox check failed. mark a Boolean property with [@@vox.check] or write a law in tags.antt
  [1]
  $ cat > tags.ml <<'EOF'
  > let keep (x : int option option) = x
  > let present (x : int option option) =
  >   match x with None -> false | Some _ -> true
  > let same x = present (keep x) = present x [@@vox.check]
  > EOF
  $ check tags.ml
  Both AnTT kernels checked 1 claim without axioms.
  tags.ml
       1  keep  no direct claim
       2  present  no direct claim
       4  same  property by Vox
  $ cat > wild.ml <<'EOF'
  > let f x = match x with Some i -> i + 1 | _ -> 0
  > EOF
  $ vox diagnose wild.ml --run
  wild.ml:1:34: V110 f with x = Some max_int fails because max_int + 1 wraps to min_int. Native call produced -4611686018427387904.
  [1]
  $ cat > wild.ml <<'EOF'
  > let f x = match x with Some i when i < max_int -> i + 1 | _ -> 0
  > EOF
  $ check wild.ml
  Both AnTT kernels checked 1 claim without axioms.
  wild.ml
       1  f  safety by Vox
  Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right].
  $ cat > more.ml <<'EOF'
  > let f (xs : int option option iarray) i = if 0 <= i && i < Iarray.length xs then Iarray.get xs i else None
  > EOF
  $ check more.ml
  Both AnTT kernels checked 1 claim without axioms.
  more.ml
       1  f  safety by Vox
  Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right].
  $ cat > more.ml <<'EOF'
  > let f x = match x with Some i when i < max_int -> i + 1 | _ -> 0 | Some i -> i
  > EOF
  $ check more.ml
  Both AnTT kernels checked 1 claim without axioms.
  The generated proof is unchanged, so this build shares an earlier kernel run.
  more.ml
       1  f  safety by Vox
  Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right].
  $ cat > unsupported.ml <<'EOF'
  > let f = function Some x -> x + 1
  > EOF
  $ check unsupported.ml
  unsupported.ml:1:1: V201 expected an exhaustive function
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ cat > unsupported.ml <<'EOF'
  > let f i = Some (i + 1) [@@vox.check]
  > EOF
  $ check unsupported.ml
  unsupported.ml:1:24: V201 [@@vox.check] requires a Boolean property
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ cat > payload.ml <<'EOF'
  > let f = function None -> None | Some x -> Some (x + 1)
  > EOF
  $ vox diagnose payload.ml --run
  payload.ml:1:48: V110 f with arg = Some max_int fails because max_int + 1 wraps to min_int. Native call produced Some (-4611686018427387904).
  [1]
  $ cat > discard.ml <<'EOF'
  > let f x = let _ = Some (x + 1) in None
  > EOF
  $ vox diagnose discard.ml --run
  discard.ml:1:24: V110 f with x = max_int fails because max_int + 1 wraps to min_int. Native call produced None.
  [1]
  $ cat > keep.ml <<'EOF'
  > let f x y = let _ = x + 1 in Some y
  > EOF
  $ vox diagnose keep.ml --run
  keep.ml:1:21: V110 f with x = max_int, y = false fails because max_int + 1 wraps to min_int. Native call produced Some false.
  [1]
  $ cat > missing.ml <<'EOF'
  > let f = function None -> false | Some x -> x <= max_int [@@vox.check]
  > EOF
  $ vox diagnose missing.ml --run
  missing.ml:1:1: V110 f with arg = None fails because the checked property returns false. Native call produced false.
  [1]
  $ cat > index.ml <<'EOF'
  > let f a i = if i >= 0 && i <= Iarray.length a then Some (Iarray.get a i) else None
  > EOF
  $ vox diagnose index.ml --run
  index.ml:1:57: V110 f with a = [: :], i = 0 fails because index 0 is outside an array of length 0. Native call produced Invalid_argument "index out of bounds".
  [1]
  $ cat > array.ml <<'EOF'
  > let f a = if Iarray.length a = 0 then None else match Iarray.get a 0 with None -> None | Some i -> Some (i + 1)
  > EOF
  $ vox diagnose array.ml --run
  array.ml:1:105: V110 f with a = [: Some max_int :] fails because max_int + 1 wraps to min_int. Native call produced Some (-4611686018427387904).
  [1]
  $ cat > absent.ml <<'EOF'
  > let f a = Iarray.length a = 0 || (match Iarray.get a 0 with None -> false | Some x -> x <= max_int) [@@vox.check]
  > EOF
  $ vox diagnose absent.ml --run
  absent.ml:1:11: V110 f with a = [: None :] fails because the checked property returns false. Native call produced false.
  [1]
  $ change readings.ml ' "limit")
  > ' ' "limit")
  > 
  > ' | change - '| Some x -> if x < max_int then Some' '| Some x -> if x <= max_int then Some' > helper.ml
  $ vox diagnose helper.ml --run
  helper.ml:3:41: V110 bump with arg = Some max_int fails because max_int + 1 wraps to min_int. Native call produced Some (-4611686018427387904).
  [1]
  $ cat > worker.ml <<'EOF'
  > let batch a =
  >   Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length a)
  >     (fun i -> match Iarray.get a i with None -> None | Some x -> Some (x + 1))
  > EOF
  $ vox diagnose worker.ml --run
  worker.ml:3:71: V110 batch with a = [: Some max_int :], callback position 0 fails because max_int + 1 wraps to min_int. Native call produced Some (-4611686018427387904).
  [1]
  $ restore lookup.ml
  $ check .
  Target lookup.ml
  Reused local evidence for 8 claims checked by both AnTT kernels without axioms.
  lookup.ml
       1  lookup  safety by Vox, author's law law_lookup in lookup.antt:15
       4  present (private)  safety by Vox
       6  exact  property by Vox
       9  step  exact goal proof_step in lookup.antt:6
      13  advances  property by Vox
      18  next  safety by Vox
      23  safe  property by Vox
  Target cell.ml
  Reused local evidence for 2 claims checked by both AnTT kernels without axioms.
  cell.ml
       1  inside  safety by Vox
       3  same  property by Vox
  Target readings.ml
  Reused local evidence for 4 claims and 12 scheduler claims checked by both AnTT kernels without axioms.
  readings.ml
       1  bump  safety by Vox
       5  batch  safety by Vox
       9  correct  property by Vox
      18  require  safety by Vox
  $ run main .
  42, absent, absent
  42
  absent
  absent
  $ cp tests/native.ml native.ml
  $ run native .
  40 indices, 320 pairs, 10 batches and both error orders passed
