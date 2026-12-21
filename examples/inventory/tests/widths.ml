(* The three integer fields have their own range proofs. The Boolean
   fields in between do not change their order in that product. *)
type row = { a : int; present : bool; b : int; good : bool; c : int }

let first xs =
  if Iarray.length xs = 0 then
    { a = 0; b = 0; c = 0; present = false; good = false }
  else Iarray.get xs 0

let different xs i j =
  if 0 <= i && i < Iarray.length xs && 0 <= j && j < Iarray.length xs then
    let x = Iarray.get xs i in
    let y = Iarray.get xs j in
    if x.good && not y.good then i <> j else true
  else true
[@@vox.check]

type flags = { red : bool; green : bool }

let consistent xs =
  Iarray.length xs = 0 || (Iarray.get xs 0).red = (Iarray.get xs 0).red
[@@vox.check]

type cell = { count : int }

let next xs =
  if Iarray.length xs = 0 then 0 else
    let b = Iarray.get xs 0 in
    if b.count < max_int then b.count + 1 else b.count
