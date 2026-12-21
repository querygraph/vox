(* Both schedules advance the same immutable panel. Validate every
   entry against a separate reference in the same way for all runs. *)
let size = 262_144

let prepare task direct =
  let input = Iarray.init size (fun i ->
    match i mod 127 with 0 -> max_int | 1 -> min_int | _ -> i - 1024) in
  let expected = Iarray.map (fun n -> if n = max_int then n else succ n) input in
  let loop run () =
    let output = run input in
    if Iarray.length output <> size then failwith "length";
    for i = 0 to size - 1 do
      if Iarray.get output i <> Iarray.get expected i then failwith "wrong counter"
    done in
  fun use ->
    if direct then use (loop (fun xs -> Iarray.init size (fun i -> Panel.advance (Iarray.get xs i))))
    else match task with
    | 0 -> use (loop Panel.press)
    | 1 -> Aurox.Parallel.with_pool (fun pool ->
        use (loop (Panel.again pool ~jobs:8 ~grain:256)))
    | _ -> invalid_arg "workload"

let () = Runner.series ~size prepare
