(* Both calls validate the same data. Admission also unpacks the
   readings. A fresh parallel call includes domain startup and teardown. *)
let size = 262_144

let readings = Iarray.init size (fun i -> i - size / 2)

let batch admit direct =
  let input = Iarray.mapi (fun i x ->
    if admit || i <> size - 1 then Some x else None) readings in
  let expected = if admit then Some readings else None in
  let run = if direct then Telemetry.direct else Telemetry.collect in
  fun () -> if run input <> expected then failwith "different readings"

let () = Runner.fresh ~size (batch true) (batch false)
