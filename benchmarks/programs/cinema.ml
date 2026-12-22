(* Submit independent frame requests, with and without invalid positions.
   All expected values are computed before entering the timed batch. *)
let size = 262_144

let () =
  let task = int_of_string Sys.argv.(3) in
  let last = 255 in
  let frames = Iarray.init size (fun i ->
    if task = 0 then i land last
    else match i land 7 with
      | 0 -> min_int
      | 1 -> max_int
      | 2 -> 256
      | 3 -> -1
      | _ -> (i / 8) land last) in
  let expected = Iarray.map (fun frame ->
    if frame < 0 || frame > last then None
    else Some ((frame + 1) mod 256)) frames in
  let check i =
    let result = Player.next (Iarray.get frames i) last in
    Option.equal Int.equal result (Iarray.get expected i) in
  Runner.run ~size ~depth:task ~grain:256 ~failure:"frame" check
