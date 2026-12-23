(* Only the second round of the loop fails, so an example needs two elements. *)
let once (a : int iarray) =
  Iarray.fold_left (fun n _ -> assert (n < 1); n + 1) 0 a
