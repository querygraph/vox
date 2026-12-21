let size = 262_144
let blank = Iarray.init size (fun i -> (i * 73 + i / 31) mod 17 < 3)

let expected =
  let previous = ref true in
  Iarray.map (fun space ->
    let start = !previous && not space in
    previous := space;
    start) blank

let prepare task direct =
  let batch run () =
    let result = run blank in
    if Iarray.length result <> size || result <> expected then failwith "wrong boundaries" in
  fun use ->
    if direct then use (batch Words.direct)
    else Aurox.Parallel.with_pool (fun pool ->
      match task with
      | 0 -> use (batch (Words.mark pool))
      | 1 -> use (batch (Words.per_item pool))
      | _ -> invalid_arg "unexpected workload")

let () = Runner.series ~size prepare
