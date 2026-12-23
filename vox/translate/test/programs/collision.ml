(* The claim is wrong. An example needs a negative and a positive cell, so at two places. *)
let same_sign (a : int iarray) i j =
  if 0 <= i && i < Iarray.length a && 0 <= j && j < Iarray.length a then
    let x = Iarray.get a i in
    let y = Iarray.get a j in
    not (x < 0 && y > 0)
  else true
[@@vox.check]
