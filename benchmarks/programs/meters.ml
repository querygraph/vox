let size = 262_144

let inputs = Iarray.init size (fun i ->
  if i mod 5 = 0 then None
  else if i mod 127 = 0 then Some max_int
  else Some (((i * 1171) land 65535) - 8192))

let entries = Iarray.init 49_152 (fun i -> i lxor 17)

let prepare task direct =
  let inspect expected values =
    Iarray.iteri (fun i x ->
      if expected (Iarray.get inputs i) <> x then failwith "incorrect meter result") values in
  match task with
  | 0 ->
      let invoke pool = Dial.batch pool ~jobs:8 ~grain:256 in
      Runner.map inputs ~direct Dial.tick invoke
        (inspect (function None -> 0 | Some n -> if n = max_int then n else succ n))
  | 1 ->
      let invoke pool = Dial.sample pool ~jobs:8 ~grain:256 entries (-1) in
      Runner.map inputs ~direct (Dial.read entries (-1)) invoke
        (inspect (function Some i when i >= 0 && i < 49_152 -> i lxor 17 | _ -> -1))
  | _ -> invalid_arg "workload"

let () = Runner.series ~size prepare
