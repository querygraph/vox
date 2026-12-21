open Bins

let size = 262_144

let prepare task direct =
  let input = Iarray.init size (fun i ->
    { count = ((i * 1171) land 65535) - 32768;
      floor = 0;
      locked = (i land 3) = 1 }) in
  let invoke f pool = f pool ~jobs:8 ~grain:256 in
  match task with
  | 0 ->
      Runner.map input ~direct pick (invoke batch) (fun result ->
        Iarray.iteri (fun i b ->
          let original = Iarray.get input i in
          let count =
            if original.locked || original.count <= 0 then original.count
            else original.count - 1 in
          if b.count <> count || b.floor <> 0 || b.locked <> original.locked then
            failwith "wrong bin") result)
  | 1 ->
      Runner.map input ~direct (fun b -> picked b (pick b)) (invoke audit) (fun result ->
        if not (Iarray.for_all Fun.id result) then failwith "wrong pick")
  | _ -> invalid_arg "workload"

let () = Runner.series ~size prepare
