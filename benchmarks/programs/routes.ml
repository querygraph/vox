(* Every route of exactly fourteen positions, at both levels. Compare
   the returned bit to an independent observation of the initial level. *)
let depth = 14
let size = 2 lsl depth

let rec route bits = function
  | 0 -> []
  | n -> (bits land 1 = 1) :: route (bits lsr 1) (n - 1)

let () =
  let paths = Iarray.init (size / 2) (fun i -> route i depth) in
  let check i =
    let level = i land 1 = 1 in
    let path = Iarray.get paths (i / 2) in
    Circuit.trip level path = level && Circuit.restored level path in
  Runner.run ~size ~depth ~grain:64 ~failure:"lost signal" check
