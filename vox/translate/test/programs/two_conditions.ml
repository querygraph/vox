(* The simpler function has a condition that the other one doesn't. *)
let some (a : int iarray) = Iarray.length a > 0
let copy (a : int iarray) = Iarray.map (fun x -> x) a
[@@vox.requires some]
let again (a : int iarray) = Iarray.init (Iarray.length a) (fun i -> Iarray.get a i)
[@@vox.same_as copy]
