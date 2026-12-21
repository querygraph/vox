let size = 262_144
let readings = Iarray.init size (fun i -> ((i * 17) lxor (i / 31)) mod 51)
let expected =
  Iarray.init size (fun i ->
    if i = 0 then false
    else Int.compare (Iarray.get readings (i - 1)) (Iarray.get readings i) < 0)

let prepare task direct =
  let batch run () =
    let result = run readings in
    if result <> expected then failwith "wrong rising edge" in
  fun use ->
    match task, direct with
    | 0, true -> use (batch Edges.direct)
    | 1, true -> use (batch Edges.serial)
    | 0, false -> use (batch Edges.fresh)
    | 1, false -> Aurox.Parallel.with_pool (fun pool ->
        use (batch (Edges.reuse pool ~jobs:8 ~grain:256)))
    | _ -> invalid_arg "unexpected workload"

let () = Runner.series ~size prepare
