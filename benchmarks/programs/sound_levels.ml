(* One checked scalar call per position. The extra program initializer
   in Radio recognizes only a one-argument command line, so it is
   silent here. Compute the reference answers before measurement. *)
let size = 262_144

let () =
  let task = int_of_string Sys.argv.(3) in
  let inputs = Iarray.init size (fun i ->
    if task = 0 then i mod 101
    else match i mod 257 with
      | 0 -> min_int
      | 1 -> max_int
      | _ -> (i * 179 mod 401) - 100) in
  let expected = Iarray.map (fun x -> min 100 (max 0 x)) inputs in
  let check i = Radio.limit (Iarray.get inputs i) = Iarray.get expected i in
  Runner.run ~size ~depth:task ~grain:256 ~failure:"volume" check
