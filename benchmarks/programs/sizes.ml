(* Keep the work, the input, the proof and pool lifetime identical.
   Only change the number of positions a worker claims at a time. *)
open Decoder

let size = 262_144

let prepare grain direct =
  let table = [| Low; High; Gap; Reserved |] in
  let input = Iarray.init size (fun i -> table.((i lxor (i lsr 8)) land 3)) in
  let run pool = audit pool ~jobs:8 ~grain in
  Runner.map input ~direct lossless run (fun result ->
    if not (Iarray.for_all Fun.id result) then failwith "missing code")

let () = Runner.series ~size prepare
