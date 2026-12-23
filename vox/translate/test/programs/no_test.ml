(* The condition doesn't test each element, so this isn't a validated call. *)
let valid (a : int iarray) = Iarray.length a > 0
let work (a : int iarray) = Iarray.map (fun x -> x) a
[@@vox.requires valid]
let run a = if valid a then Some (work a) else None
