Check two reads of immutable records and one returned bin per worker.

  $ . ../test.sh
  $ edit bins.ml 'not b.locked && ' ''
  $ check bins.ml
  bins.antt:9:30: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `law_pick`: as printed, the two types first differ where one has `vox.Code.pick` (expected), at the start, and the other has `◌≡◌` (found)
    this proves an equation, and none is wanted here
    expected type `vox.Code.pick lo hi (Make_bin count floor true) (λ q. q ≡ Make_bin count floor true)`
    but this has type `◌≡◌ {?ℓ0} {A = ?0 lo hi count floor} (?1 lo hi count floor) (?1 lo hi count floor)`
    here `?0` is the implicit argument {A} of `refl` (introduced at 10:30), `?1` is the implicit argument {a} of `refl` (introduced at 10:30), `?ℓ0` is the level argument {ℓ} of `refl` (introduced at 10:30)
    computed as far as it goes, the expected one begins `(((x : ℕ) × Path ℤ (suc_ℤ floor +ℤ pos x) count) → (((x : ℕ) × Path ℤ (lo +ℤ pos x) (pred_ℤ count)) × ((x : ℕ) × Path ℤ (pred_ℤ …`
    (to paste this, add: from std.Int use pos, pred_ℤ, suc_ℤ, ◌+ℤ◌; from std.Nat use ℕ)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ cat > wrong.ml <<'EOF'
  > type bin = { count : int; floor : int; locked : bool }
  > let bad pool ~jobs ~grain bins =
  >   Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length bins)
  >     (fun i ->
  >       let b = Iarray.get bins i in
  >       if not b.locked && b.floor <= b.count then { b with count = b.count - 1 } else b)
  > EOF
  $ vox diagnose wrong.ml --run
  wrong.ml:6:67: V110 bad with ~jobs:2 ~grain:1, bins = [: { count = min_int; floor = min_int; locked = false } :], callback position 0 fails because min_int - 1 wraps to max_int. Native call produced { count = 4611686018427387903; floor = -4611686018427387904; locked = false }.
  [1]
  $ cat > crossed.ml <<'EOF'
  > type bin = { count : int; floor : int; locked : bool }
  > let bad bins i j =
  >   if 0 <= i && i < Iarray.length bins && 0 <= j && j < Iarray.length bins then
  >     let x = Iarray.get bins i in
  >     let y = Iarray.get bins j in
  >     x.locked = y.locked
  >   else true
  > [@@vox.check]
  > EOF
  $ vox diagnose crossed.ml --run
  crossed.ml:3:3: V110 bad with bins = [: { count = 0; floor = 0; locked = true }; { count = 0; floor = 0; locked = false } :], i = 0, j = 1 fails because the checked property returns false. Native call produced false.
  [1]
  $ cp tests/widths.ml widths.ml
  $ check widths.ml
  Both AnTT kernels checked 4 claims without axioms.
  widths.ml
       5  first  safety by Vox
      10  different  property by Vox
      20  consistent  property by Vox
      26  next  safety by Vox
  $ restore bins.ml
  $ check bins.ml
  Both AnTT kernels checked 7 claims and 24 scheduler claims without axioms.
  bins.ml
       3  available  safety by Vox
       5  picked  safety by Vox
      10  pick  contract by Vox, author's law law_pick in bins.antt:6
      13  agrees  property by Vox
      20  batch  safety by Vox
      24  audit  property by Vox
  batch checks ~jobs then ~grain and rejects nonpositive values.
  batch requires pool on its owning coordinator inside with_pool with no other active batch.
  audit checks ~jobs then ~grain and rejects nonpositive values.
  audit requires pool on its owning coordinator inside with_pool with no other active batch.
  pick ensures picked
  $ run main bins.ml
  3 -> 2
  3 -> 3
  1 -> 1
  $ cp tests/native.ml native.ml
  $ run native bins.ml
  162 bins, 26896 pairs of indices and 42 batch settings passed
