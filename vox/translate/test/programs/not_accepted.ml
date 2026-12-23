(* The assertion fails for 6 and 7. The search knows little about a quotient, so it suggests
   1 instead. The function doesn't accept 1, so Vox must not show it as an example. *)
let half_is_three x = x / 2 = 3

let small x =
  assert (x < 1);
  x
[@@vox.requires half_is_three]
