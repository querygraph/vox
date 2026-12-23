Use one immutable band from each worker and trace a broken comparison.

  $ . ../test.sh
  $ edit band.ml 'active && r.' ''
  $ check band.ml
  band.antt:8:31: V302 AnTT could not discharge this obligation.
  TypeMismatch: in `law_next`: expected type `vox.Code.next lo hi (Make_band start stop false) n (λ y. y ≡ n)`
    but this has type `◌≡◌ {?ℓ0} {A = ?0 lo hi start stop n} (?1 lo hi start stop n) (?1 lo hi start stop n)`
    this proves an equation, and none is wanted here
    here `?0` is the implicit argument {A} of `refl` (introduced at 9:31), `?1` is the implicit argument {a} of `refl` (introduced at 9:31), `?ℓ0` is the level argument {ℓ} of `refl` (introduced at 9:31)
    computed as far as it goes, the expected one begins `(((x : ℕ) × Path ℤ (start +ℤ pos x) n) → (((x : ℕ) × Path ℤ (suc_ℤ n +ℤ pos x) stop) → (((x : ℕ) × Path ℤ (lo +ℤ pos x) (suc_ℤ n)) …`
    (to paste this, add: from std.Int use pos, suc_ℤ, ◌+ℤ◌; from std.Nat use ℕ)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ cat > wrong.ml <<'EOF'
  > type band = { start : int; stop : int; active : bool }
  > let bad pool ~jobs ~grain r xs =
  >   Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length xs)
  >     (fun i ->
  >       let n = Iarray.get xs i in
  >       if r.active && r.start <= n && n <= r.stop then n + 1 else n)
  > EOF
  $ vox diagnose wrong.ml --run
  wrong.ml:6:55: V110 bad with ~jobs:2 ~grain:1, r = { start = 0; stop = max_int; active = true }, xs = [: max_int :], callback position 0 fails because max_int + 1 wraps to min_int. Native call produced -4611686018427387904.
  [1]
  $ restore band.ml
  $ check band.ml
  Both AnTT kernels checked 7 claims and 24 scheduler claims without axioms.
  band.ml
       3  allowed  safety by Vox
       4  advanced  safety by Vox
       5  next  contract by Vox, author's law law_next in band.antt:6
       6  exact  property by Vox
       8  batch  safety by Vox
      12  audit  property by Vox
  batch checks ~jobs then ~grain and rejects nonpositive values.
  batch requires pool on its owning coordinator inside with_pool with no other active batch.
  audit checks ~jobs then ~grain and rejects nonpositive values.
  audit requires pool on its owning coordinator inside with_pool with no other active batch.
  next ensures advanced
  $ run main band.ml
  7 9 10 11 11
  $ cp tests/native.ml native.ml
  $ run native band.ml
  162 bands, 1458 scalar inputs, 810 batch settings passed
