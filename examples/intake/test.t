Verify public callers that discharge a private worker's condition.

  $ . ../test.sh
  $ check intake.ml
  Both AnTT kernels checked 8 claims without axioms.
  intake.ml
       1  valid (private)  safety by Vox
       4  later (private)  safety by Vox
       7  advance (private)  contract by Vox
      11  try_advance  validated entry by Vox using valid then advance
      14  present (private)  safety by Vox
      17  original (private)  safety by Vox
      21  copy (private)  contract by Vox
      26  collect  validated entry by Vox using present then copy
  advance requires valid ensures_each later
  copy requires present ensures_each original
  $ run main intake.ml
  accepted 3 2 -2 9
  rejected
  accepted 2 4 0
  rejected
  accepted 0
  $ cp tests/native.ml native.ml
  $ run native intake.ml
  13237 public calls checked
  $ change intake.ml 'if valid xs then Some (advance xs) else None' 'Some (advance xs)' | change - 'let valid ' 'let ok (xs : int iarray) = Iarray.for_all (fun _ -> true) xs
  > let valid ' > bad.ml
  $ check bad.ml
  bad.ml:13:3: V201 expected if valid xs then Some (work xs) else None
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ change intake.ml 'Some (advance xs) else None' 'None else Some (advance xs)' | change - 'let valid ' 'let ok (xs : int iarray) = Iarray.for_all (fun _ -> true) xs
  > let valid ' > bad.ml
  $ check bad.ml
  bad.ml:13:30: V201 expected None on this branch of the validated call
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ change intake.ml '(advance xs)' 'xs' | change - 'let valid ' 'let ok (xs : int iarray) = Iarray.for_all (fun _ -> true) xs
  > let valid ' > bad.ml
  $ check bad.ml
  bad.ml:13:25: V201 call a function defined earlier in this module
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ change intake.ml '  if valid' '  if ok' | change - 'let valid ' 'let ok (xs : int iarray) = Iarray.for_all (fun _ -> true) xs
  > let valid ' > bad.ml
  $ check bad.ml
  bad.ml:13:6: V201 use the worker's declared Iarray.for_all precondition here
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ cat > bad.ml <<'EOF'
  > let good (xs : int iarray) (_ : int iarray) =
  >   Iarray.for_all (fun n -> n < max_int) xs
  > let work (xs : int iarray) (_ : int iarray) = Iarray.map succ xs [@@vox.requires good]
  > let call a b = if good a b then Some (work b a) else None
  > EOF
  $ check bad.ml
  bad.ml:4:44: V201 pass the same unmodified arguments in order to the validator and worker
  Vox cannot check this construct yet. No proof was issued.
  [1]
  $ cat > bad.ml <<'EOF'
  > let valid (xs : int iarray) =
  >   Iarray.for_all (fun x -> x <= max_int) xs
  > 
  > let later (xs : int iarray) i n =
  >   0 <= i && i < Iarray.length xs && Iarray.get xs i < n
  > 
  > let advance (xs : int iarray) = Iarray.map succ xs
  > [@@vox.requires valid]
  > [@@vox.ensures_each later]
  > 
  > let try_advance (xs : int iarray) =
  >   if valid xs then Some (advance xs) else None
  > 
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
  > 
  > let collect (xs : int option iarray) =
  >   if present xs then Some (copy xs) else None
  > EOF
  $ vox diagnose bad.ml --run
  bad.ml:7:44: V110 advance with xs = [: max_int :], callback position 0 fails because max_int + 1 wraps to min_int. Native valid accepted the entire input. Native call produced -4611686018427387904.
  [1]
  $ edit bad.ml 'x -> Option.get x' '_ -> 0'
  $ edit bad.ml ' x -> x <=' ' x -> x <'
  $ vox diagnose bad.ml --run
  bad.ml:22:3: V110 copy with xs = [: Some (-1) :], callback position 0 fails because the result violates original([: Some (-1) :], 0, 0). Native present accepted the entire input. Native test original returned false. Native call produced 0.
  [1]
