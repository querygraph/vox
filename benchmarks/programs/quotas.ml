open Quota

let size = 262_144

let prepare task direct =
  let input = Iarray.init size (fun i -> ((i * 1171) land 65535) - 32768) in
  let invoke f pool = f pool ~jobs:8 ~grain:256 in
  match task with
  | 0 ->
      Runner.map input ~direct first (invoke batch) (fun result ->
        Iarray.iteri (fun i q ->
          let limit = Iarray.get input i in
          let used = if limit > 0 then 1 else 0 in
          if q.paused || q.used <> used || q.limit <> limit then failwith "bad quota")
          result)
  | 1 ->
      Runner.map input ~direct valid (invoke audit) (fun result ->
        if not (Iarray.for_all Fun.id result) then failwith "unexpected quota")
  | _ -> invalid_arg "workload"

let () = Runner.series ~size prepare
