Follow the first lookup from a blank directory using the installed command.

  $ . ../test.sh
  $ hide lookup.ml
  $ cat > lookup.ml <<'EOF'
  > let read (a : int iarray) i =
  >   if 0 <= i && i < Iarray.length a then Some (Iarray.get a 0)
  >   else None
  > EOF
  $ hide lookup.mli
  $ check lookup.ml
  Both AnTT kernels checked 1 claim without axioms.
  lookup.ml
       1  read  safety by Vox
  Safety only. To check which answer you get, add a Boolean property with [@@vox.check] or a result predicate such as [@@vox.ensures right].
  $ restore lookup.ml
  $ restore lookup.mli
  $ edit lookup.ml '(Iarray.get a i' '(Iarray.get a 0'
  $ vox diagnose lookup.ml --run
  lookup.ml:7:3: V110 read with a = [: 0; 1 :], i = 1 fails because the result violates right([: 0; 1 :], 1, Some (0)). Native test right returned false. Native call produced Some (0).
  [1]
  $ restore lookup.ml
  $ check lookup.ml
  Both AnTT kernels checked 2 claims without axioms.
  lookup.ml
       1  right  safety by Vox
       6  read  contract by Vox
  read ensures right
