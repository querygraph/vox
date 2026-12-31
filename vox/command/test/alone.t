A library is first checked in the form that a caller can link to. There the prover for data gets a
comparison of integers next to a record, and it only tells negative, zero and positive numbers apart.
That isn't enough for 100.

  $ cat > box.ml <<'END'
  > type t = { size : int }
  > let fits (_ : int) (b : t) = 0 <= b.size && b.size <= 100
  > let make n = { size = (if n < 0 then 0 else if n > 100 then 100 else n) } [@@vox.ensures fits]
  > let size b = b.size
  > let clamp n = if n < 0 then 0 else if n > 100 then 100 else n
  > END
  $ cat > box.mli <<'END'
  > type t = { size : int }
  > val fits : int -> t -> bool
  > val make : int -> t [@@vox.ensures fits]
  > val size : t -> int
  > val clamp : int -> int
  > END

Alone, the library has a proof of its rule.

  $ vox check box.ml | grep contract
       3  make  contract by Vox

Nobody links to the proof of a library with a type of its own. A caller gets copies of what it uses. So
the library has the same proof when a caller brings it along. This caller shares the type.

  $ cat > user.ml <<'END'
  > let small n = Box.fits n (Box.make n)
  > [@@vox.check]
  > END
  $ vox check user.ml --using box.ml | grep 'contract\|property'
       3  make  contract by Vox
       1  small  property by Vox

This one only uses a function on integers.

  $ cat > plain.ml <<'END'
  > let same n = Box.clamp (Box.clamp n) = Box.clamp n
  > [@@vox.check]
  > END
  $ vox check plain.ml --using box.ml | grep 'contract\|property'
       3  make  contract by Vox
       1  same  property by Vox

This one runs a function of the library on each element of an array, in parallel. It has the library's part
in its own proof.

  $ cat > many.ml <<'END'
  > let all pool ~jobs ~grain xs =
  >   Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length xs) (fun i -> Box.make (Iarray.get xs i))
  > END
  $ vox check many.ml --using box.ml | grep 'contract\|safety'
       2  fits  safety by Vox
       3  make  contract by Vox
       5  clamp  safety by Vox
       1  all  safety by Vox

The result of the library says which form it has, and a later check of it takes the same way.

  $ grep -l '"alone":true' _build/vox/*/result.json | wc -l | tr -d ' '
  1
  $ vox check user.ml --using box.ml | grep Reused
  Reused local evidence for 3 claims checked by both AnTT kernels without axioms.
  Reused local evidence for 1 claim checked by both AnTT kernels without axioms.

A proof that is kept in a folder has the proof of the library inside, and can be verified there.

  $ vox prove user.ml --using box.ml --out kept | head -1
  Reused local evidence for 1 claim checked by AnTT kernels new and proved without axioms.
  $ grep -c '"alone":true' kept/libraries/Box/result.json
  1
  $ vox verify --module user.ml --using box.ml kept
  Consistent with user.ml and its proof inputs.

A rule that is false still gets its example.

  $ sed -i.bak 's/n > 100 then 100/n > 100 then 101/' box.ml
  $ vox check user.ml --using box.ml 2>&1 | grep -o 'V[0-9]* .*' | cut -c1-120
  V110 make with n = 101 fails because the result violates fits(101, { size = 101 }).
