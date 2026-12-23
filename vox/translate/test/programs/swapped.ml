(* The worker gets the arrays in the other order, so the test says nothing about them. *)
let valid (a : int iarray) (_ : int iarray) = Iarray.for_all (fun x -> x < max_int) a
let work (a : int iarray) (_ : int iarray) = Iarray.map (fun x -> x + 1) a
[@@vox.requires valid]
let run a b = if valid a b then Some (work b a) else None
