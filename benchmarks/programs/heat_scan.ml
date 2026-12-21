let size = 262_144
let limit = 25
let readings = Iarray.init size (fun i -> ((i * 17) lxor (i / 31)) mod 51)
let expected = Iarray.init size (fun i -> limit < Iarray.get readings i)

let prepare task direct =
  let batch run () =
    let result = run limit readings in
    if result <> expected then failwith "wrong temperature mask" in
  fun use ->
    if direct then use (batch Heat.direct)
    else Aurox.Parallel.with_pool (fun pool ->
      match task with
      | 0 -> use (batch (Heat.fixed pool))
      | 1 -> use (batch (Heat.scan pool ~jobs:8 ~grain:256))
      | _ -> invalid_arg "unexpected workload")

let () = Runner.series ~size prepare
