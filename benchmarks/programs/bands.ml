open Band

let size = 262_144

let prepare task direct =
  let input = Iarray.init size (fun i -> ((i * 1171) land 65535) - 32768) in
  let r = { start = -8192; stop = 16384; active = true } in
  let invoke f pool = f pool ~jobs:8 ~grain:256 r in
  match task with
  | 0 ->
      Runner.map input ~direct (next r) (invoke batch) (fun result ->
        Iarray.iteri (fun i n ->
          let before = Iarray.get input i in
          let step = if before < r.start || before >= r.stop then 0 else 1 in
          if n <> before + step then failwith "wrong step") result)
  | 1 ->
      Runner.map input ~direct (exact r) (invoke audit) (fun result ->
        if not (Iarray.for_all Fun.id result) then failwith "unexpected reading")
  | _ -> invalid_arg "workload"

let () = Runner.series ~size prepare
