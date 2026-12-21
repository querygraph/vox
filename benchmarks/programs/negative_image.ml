(* Both treatments measure the same pooled batch against a
   different sequential implementation on the same input. *)
let size = 262_144

let pixels = Iarray.init size (fun i ->
  match i land 1023 with
  | 0 -> min_int
  | 1 -> max_int
  | _ -> ((i * 313) land 511) - 128)

let expected = Iarray.map (fun x ->
  Int64.to_int (Int64.max 0L (Int64.min 255L (Int64.sub 255L (Int64.of_int x))))) pixels

let prepare task direct =
  let batch run () =
    let result = run pixels in
    if Iarray.length result <> size || not (Iarray.for_all2 Int.equal result expected) then
      failwith "negative" in
  fun use ->
    if direct then
      match task with
      | 0 -> use (batch Negative.original)
      | 1 -> use (batch Negative.direct)
      | _ -> invalid_arg "negative task"
    else
      Aurox.Parallel.with_pool (fun pool ->
        use (batch (Negative.batch pool ~jobs:8 ~grain:256)))

let () = Runner.series ~size prepare
