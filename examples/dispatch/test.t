The stock protocol has a typed public boundary and two real clients.

  $ . ../test.sh
  $ check shelf.ml
  Both AnTT kernels checked 7 claims without axioms.
  shelf.ml
       1  within  safety by Vox
       2  take  exact goal proof_take in shelf.antt:1
       4  empty (private)  safety by Vox
       5  ready  safety by Vox
       6  shipped  safety by Vox
       7  ship  contract by Vox, rule for callers by Vox
  take requires within
  ship requires ready ensures shipped
  $ check catalog.ml --using shelf.ml
  Reused local evidence for 7 claims checked by both AnTT kernels without axioms.
  shelf.ml
       1  within  safety by Vox
       2  take  exact goal proof_take in shelf.antt:1
       4  empty (private)  safety by Vox
       5  ready  safety by Vox
       6  shipped  safety by Vox
       7  ship  contract by Vox, rule for callers by Vox
  take requires within
  ship requires ready ensures shipped
  Both AnTT kernels checked 4 claims without axioms.
  catalog.ml
       1  find  safety by Vox, author's law law_find in catalog.antt:6
       4  available  safety by Vox
       9  exact  property by Vox
  $ check dispatch.ml --using shelf.ml
  Reused local evidence for 7 claims checked by both AnTT kernels without axioms.
  shelf.ml
       1  within  safety by Vox
       2  take  exact goal proof_take in shelf.antt:1
       4  empty (private)  safety by Vox
       5  ready  safety by Vox
       6  shipped  safety by Vox
       7  ship  contract by Vox, rule for callers by Vox
  take requires within
  ship requires ready ensures shipped
  Both AnTT kernels checked 4 claims and 12 scheduler claims without axioms.
  dispatch.ml
       1  reserve  safety by Vox
       4  batch  safety by Vox
       8  correct  property by Vox
      17  require  safety by Vox
  Relies on the rules of Shelf.ship. Each library has its own proof.
  $ hide shelf.antt
  $ cat > shelf.antt <<'EOF'
  > proof_take : Code.Goal_take
  > proof_take A lo hi _ _ cap _ _ xs _ _ i _ _ = ?
  > EOF
  $ check catalog.ml --using shelf.ml
  shelf.antt:2:47: V302 Unfinished AnTT goal ? in `proof_take`
      A : Type 0
      lo : ℤ
      hi : ℤ
      _ : vox.Code.Machine.Le lo (pred_ℤ (pos 0))
      _ : vox.Code.Machine.Le (suc_ℤ (pos 0)) hi
      cap : ℤ
      _ : vox.Code.Machine.Le (pos 0) cap
      _ : vox.Code.Machine.Le cap hi
      xs : vox.Code.Machine.Buffer A
      _ : vox.Code.Machine.Le (pos 0) xs.0
      _ : vox.Code.Machine.Le xs.0 cap
      i : ℤ
      _ : vox.Code.Machine.Le lo i
      _ : vox.Code.Machine.Le i hi
    ⊢   ( vox.Code.Machine.Le (pos 0) i →
              ( vox.Code.Machine.Le (suc_ℤ i) xs.0 →
                    (   (   (x : ℕ)
                          × pos 0 +ℤ pos x ≡ i )
                      × ( (x : ℕ)
                      × suc_ℤ i +ℤ pos x ≡ xs.0 ))
                  × ( vox.Code.Machine.Index xs.0 i →
                        Unit {0} ))
            × ( vox.Code.Machine.Le xs.0 i →
                  Unit {0} ))
      × ( vox.Code.Machine.Le (suc_ℤ i) (pos 0) →
            Unit {0} )
      (computed from: vox.Code.Contract.given (vox.Code.within lo hi xs i) (vox.Code.take lo hi xs i (λ x. Unit {0})))
      (to paste this, add: from std.Int use pos, pred_ℤ, suc_ℤ, ℤ, ◌+ℤ◌; from std.Nat use ℕ; from std.Path use ◌≡◌)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ hide catalog.antt
  $ cat > catalog.antt <<'EOF'
  > from std.Int use ℤ
  > from std.Option use some
  > from std.Path use ◌≡◌, ap, refl
  > from Code.Machine use Buffer, Index, before, same, sameCell, impossible
  > 
  > law_find : {A : Type 0} → (lo hi : ℤ) (xs : Buffer A) (i : ℤ) →
  >   (at : Index xs.0 i) →
  >   Code.find lo hi xs i (λ answer. answer ≡ some (xs.1 i at))
  > law_find lo hi xs i at = ?
  > EOF
  $ restore shelf.antt
  $ check catalog.ml --using shelf.ml
  catalog.antt:9:26: V302 Unfinished AnTT goal ? in `law_find`
      A : Type 0  (not in scope)
      lo : ℤ
      hi : ℤ
      xs : Buffer A
      i : ℤ
      at : Index xs.0 i
    ⊢   ( vox.Code.Machine.Le (pos 0) i →
              ( vox.Code.Machine.Le (suc_ℤ i) xs.0 →
                    ( vox.Code.Machine.Le (pos 0) i →
                          ( vox.Code.Machine.Le (suc_ℤ i) xs.0 →
                                true ≡ true
                              × ( (   (   (x : ℕ)
                                        × pos 0 +ℤ pos x ≡ i )
                                    × ( (x : ℕ)
                                    × suc_ℤ i +ℤ pos x ≡ xs.0 ))
                              × ( (p : Index xs.0 i) →
                                    vox.Code.Machine.value (some (xs.1 i p)) (λ answer. answer ≡ some (xs.1 i at)) )))
                        × ( vox.Code.Machine.Le xs.0 i →
                                false ≡ true
                              × ( (   (   (x : ℕ)
                                        × pos 0 +ℤ pos x ≡ i )
                                    × ( (x : ℕ)
                                    × suc_ℤ i +ℤ pos x ≡ xs.0 ))
                              × ( (p : Index xs.0 i) →
                                    vox.Code.Machine.value (some (xs.1 i p)) (λ answer. answer ≡ some (xs.1 i at)) ))))
                  × ( vox.Code.Machine.Le (suc_ℤ i) (pos 0) →
                          false ≡ true
                        × ( (   (   (x : ℕ)
                                  × pos 0 +ℤ pos x ≡ i )
                              × ( (x : ℕ)
                              × suc_ℤ i +ℤ pos x ≡ xs.0 ))
                        × ( (p : Index xs.0 i) →
                              vox.Code.Machine.value (some (xs.1 i p)) (λ answer. answer ≡ some (xs.1 i at)) ))))
            × ( vox.Code.Machine.Le xs.0 i →
                  vox.Code.Machine.value (vox.Code.Choice.absent A) (λ answer. answer ≡ some (xs.1 i at)) ))
      × ( vox.Code.Machine.Le (suc_ℤ i) (pos 0) →
            vox.Code.Machine.value (vox.Code.Choice.absent A) (λ answer. answer ≡ some (xs.1 i at)) )
      (computed from: vox.Code.find lo hi xs i (λ answer. answer ≡ some (xs.1 i at)))
      (`A` is not in scope at this hole, so this text does not paste back. An implicit argument can be bound in the clause first)
      (to paste this, add: from std.Bool use false, true; from std.Int use pos, suc_ℤ, ◌+ℤ◌; from std.Nat use ℕ)
  This proof is incomplete. Check the obligation and the proposed proof.
  [1]
  $ restore catalog.antt
  $ edit shelf.ml 'stock = stock - 1' '(stock : int) = stock'
  $ check catalog.ml --using shelf.ml
  shelf.ml:7:26: V110 ship with stock = 1 fails because the result violates shipped(1, 1).
  The model found a counterexample.
  [1]
  $ restore shelf.ml
  $ cat > zero.ml <<'EOF'
  > let f x = Shelf.ship x
  > EOF
  $ vox diagnose zero.ml --using shelf.ml --run
  zero.ml:1:11: V110 f with x = 0 fails because the call to Shelf.ship requires Shelf.ready(0). Native test Shelf.ready returned false. Native call produced -1.
  [1]
  $ cat > guard.ml <<'EOF'
  > let ready x = x >= 0
  > let f x = if ready x then Shelf.ship x else x
  > EOF
  $ vox diagnose guard.ml --using shelf.ml --run
  guard.ml:2:27: V110 f with x = 0 fails because the call to Shelf.ship requires Shelf.ready(0). Native test Shelf.ready returned false. Native call produced -1.
  [1]
  $ cat > discard.ml <<'EOF'
  > let f x = let _ = Shelf.ship x in true
  > EOF
  $ vox diagnose discard.ml --using shelf.ml --run
  discard.ml:1:19: V110 f with x = 0 fails because the call to Shelf.ship requires Shelf.ready(0). Native test Shelf.ready returned false. Native call produced true.
  [1]
  $ cat > over.ml <<'EOF'
  > let f (a : int iarray) = Shelf.take a (Iarray.length a)
  > EOF
  $ vox diagnose over.ml --using shelf.ml --run
  over.ml:1:26: V110 f with a = [: :] fails because the call to Shelf.take requires Shelf.within([: :], 0). Native test Shelf.within returned false. Native call produced Invalid_argument "index out of bounds".
  [1]
  $ cat > worker.ml <<'EOF'
  > let f xs =
  >   Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length xs)
  >     (fun i -> Shelf.ship (Shelf.take xs i))
  > EOF
  $ vox diagnose worker.ml --using shelf.ml --run
  worker.ml:3:15: V110 f with xs = [: 0 :], callback position 0 fails because the call to Shelf.ship requires Shelf.ready(0). Native test Shelf.ready returned false. Native call produced -1.
  [1]
  $ cat > past.ml <<'EOF'
  > let f (xs : int iarray) =
  >   Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length xs)
  >     (fun i -> Shelf.take xs (i + 1))
  > EOF
  $ vox diagnose past.ml --using shelf.ml --run
  past.ml:3:15: V110 f with xs = [: 0 :], callback position 0 fails because the call to Shelf.take requires Shelf.within([: 0 :], 1). Native test Shelf.within returned false. Sequential publication stops at position 0. Native call produced Invalid_argument "index out of bounds".
  [1]
  $ vox diagnose past.ml --using shelf.ml --max-elements 0 --run
  past.ml:3:15: V110 f with xs = [: 0 :], callback position 0 fails because the call to Shelf.take requires Shelf.within([: 0 :], 1). Native replay needs 4 elements. Raise --max-elements to run it.
  [1]
  $ check .
  Target shelf.ml
  Reused local evidence for 7 claims checked by both AnTT kernels without axioms.
  shelf.ml
       1  within  safety by Vox
       2  take  exact goal proof_take in shelf.antt:1
       4  empty (private)  safety by Vox
       5  ready  safety by Vox
       6  shipped  safety by Vox
       7  ship  contract by Vox, rule for callers by Vox
  take requires within
  ship requires ready ensures shipped
  Target catalog.ml
  Reused local evidence for 4 claims checked by both AnTT kernels without axioms.
  catalog.ml
       1  find  safety by Vox, author's law law_find in catalog.antt:6
       4  available  safety by Vox
       9  exact  property by Vox
  Target dispatch.ml
  Reused local evidence for 4 claims and 12 scheduler claims checked by both AnTT kernels without axioms.
  dispatch.ml
       1  reserve  safety by Vox
       4  batch  safety by Vox
       8  correct  property by Vox
      17  require  safety by Vox
  Relies on the rules of Shelf.ship. Each library has its own proof.
  $ run main .
  ink, 3 left
  paper unavailable
  clips, 0 left
  $ cp tests/native.ml native.ml
  $ run native .
  stock updates, catalog and exception order passed
  $ edit shelf.ml 'ship stock = ' 'ship stock = if stock = 1 then 0 else '
  $ check .
  Target shelf.ml
  Both AnTT kernels checked 7 claims without axioms.
  shelf.ml
       1  within  safety by Vox
       2  take  exact goal proof_take in shelf.antt:1
       4  empty (private)  safety by Vox
       5  ready  safety by Vox
       6  shipped  safety by Vox
       7  ship  contract by Vox, rule for callers by Vox
  take requires within
  ship requires ready ensures shipped
  Target catalog.ml
  Both AnTT kernels checked 4 claims without axioms.
  The generated proof is unchanged, so this build shares an earlier kernel run.
  catalog.ml
       1  find  safety by Vox, author's law law_find in catalog.antt:6
       4  available  safety by Vox
       9  exact  property by Vox
  Target dispatch.ml
  Both AnTT kernels checked 4 claims and 12 scheduler claims without axioms.
  The generated proof is unchanged, so this build shares an earlier kernel run.
  dispatch.ml
       1  reserve  safety by Vox
       4  batch  safety by Vox
       8  correct  property by Vox
      17  require  safety by Vox
  Relies on the rules of Shelf.ship. Each library has its own proof.
  $ run main .
  ink, 3 left
  paper unavailable
  clips, 0 left
  $ run native .
  stock updates, catalog and exception order passed
  $ cat > cart.ml <<'EOF'
  > let f x = if Crate.room x then Crate.more x else x
  > let expected x = x > max_int - 5 || f x = x + 5 [@@vox.check]
  > EOF
  $ cat > crate.ml <<'EOF'
  > let room x = x <= max_int - 5
  > let more x = x + 5
  > EOF
  $ cat > crate.mli <<'EOF'
  > val room : int -> bool
  > val more : int -> int [@@vox.requires room]
  > EOF
  $ check cart.ml --using crate.ml
  Both AnTT kernels checked 2 claims without axioms.
  crate.ml
       1  room  safety by Vox
       2  more  contract by Vox
  more requires room
  Both AnTT kernels checked 2 claims without axioms.
  cart.ml
       1  f  safety by Vox
       2  expected  property by Vox
