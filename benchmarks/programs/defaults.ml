(* Compare a strict, already computed default with an explicit match.
   Both workers are required to satisfy Config.expected. *)
let size = 262_144
let fallback = Sys.opaque_identity (-13)

let prepare task direct =
  let input = Iarray.init size (fun i ->
    match i mod 67 with
    | 0 -> Some min_int
    | 1 -> Some max_int
    | _ when i mod 4 = 0 -> None
    | _ -> Some ((1171 * i land 65535) - 8192)) in
  let reference = function Some n -> n | None -> fallback in
  let expected = Iarray.map reference input in
  let check results =
    for i = 0 to size - 1 do
      if Iarray.get results i <> Iarray.get expected i then failwith "wrong default"
    done in
  let schedule f pool = f pool ~jobs:8 ~grain:256 fallback in
  match task with
  | 0 -> Runner.map input ~direct (Config.choose fallback) (schedule Config.fill) check
  | 1 -> Runner.map input ~direct reference (schedule Config.select) check
  | _ -> invalid_arg "workload"

let () = Runner.series ~size prepare
