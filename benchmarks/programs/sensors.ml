open Gauge

let size = 262_144

let prepare task direct =
  let input = Iarray.init size (fun i ->
    {station = i; level = ((i * 1171) land 65535) - 32768}) in
  match task with
  | 0 ->
      let run pool = Survey.batch pool ~jobs:8 ~grain:256 in
      Runner.map input ~direct clamp run (fun result ->
        Iarray.iteri (fun i r ->
          if r.station <> i || r.level <> max 0 (Iarray.get input i).level then
            failwith "wrong reading") result)
  | 1 ->
      let run pool = Survey.audit pool ~jobs:8 ~grain:256 in
      Runner.map input ~direct clean run (fun result ->
        if not (Iarray.for_all Fun.id result) then failwith "negative reading")
  | _ -> invalid_arg "workload"

let () = Runner.series ~size prepare
