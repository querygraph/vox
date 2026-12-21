(* The timed body checks both the reading and its availability.
   Prepare one sample at every index, with both signed limits. *)
let () =
  let size = 262_144 and task = int_of_string Sys.argv.(3) in
  let levels = Iarray.init size (fun i ->
    match i land 63 with
    | 0 -> min_int
    | 1 -> max_int
    | _ -> ((i * 257) land 65_535) - 32_768) in
  let count = match task with
    | 0 -> size
    | 1 -> size / 2
    | _ -> invalid_arg "probe task" in
  let flags = Iarray.init count (fun i -> task = 0 || i mod 3 = 0) in
  let expected = Iarray.init size (fun i ->
    if task = 1 && (i >= size / 2 || i mod 3 <> 0) then None
    else Some (Int.max 0 (Iarray.get levels i))) in
  let check i =
    match Probe.sample levels flags i, Iarray.get expected i with
    | None, None -> true
    | Some x, Some y -> x = y
    | _ -> false in
  Runner.run ~size ~depth:task ~grain:1024 ~failure:"probes" check
