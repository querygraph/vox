let size = 262_144

let prepare task direct =
  let bytes = Iarray.init (3 * 65536 - 1) (fun i -> (i lxor 173) land 255) in
  let pixels = Iarray.init size (fun i -> ((i * 1171) land 131071) - 16384) in
  match task with
  | 0 ->
      let invoke pool = Rgb.gather pool ~jobs:8 ~grain:256 bytes in
      Runner.map pixels ~direct (Rgb.channel bytes) invoke (fun result ->
        Iarray.iteri (fun i value ->
          let p = Iarray.get pixels i in
          match value with
          | Some x when p >= 0 && p < 65535 && Iarray.get bytes (p + p + p + 2) = x -> ()
          | None when p < 0 || p >= 65535 -> ()
          | _ -> failwith "wrong blue channel") result)
  | 1 ->
      let invoke pool = Rgb.audit pool ~jobs:8 ~grain:256 in
      Runner.map pixels ~direct Rgb.exact invoke (fun result ->
        if not (Iarray.for_all Fun.id result) then failwith "wrong offset")
  | _ -> invalid_arg "workload"

let () = Runner.series ~size prepare
