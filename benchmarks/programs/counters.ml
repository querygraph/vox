(* A preconditioned read compiled in a worker and a direct client.
   The condition describes the call without adding a runtime test. *)
let size = 262_144

let inputs () =
  Iarray.init size (fun i ->
    match i mod 256 with
    | 0 -> max_int
    | 1 -> min_int
    | _ -> (i * 37) mod 997 - 500)

let batch direct =
  let values = inputs () in
  let at i = Counts.read values i in
  fun () ->
    let result = if direct then Iarray.init size at else Counts.batch values in
    if Iarray.length result <> size then failwith "length";
    for i = 0 to size - 1 do
      if Iarray.get result i <> Iarray.get values i then failwith "wrong reading"
    done

let correct direct =
  let values = inputs () in
  let at i = Counts.read values i = Iarray.get values i in
  fun () ->
    let result = if direct then Iarray.init size at else Counts.correct values in
    if Iarray.length result <> size || not (Iarray.for_all Fun.id result) then
      failwith "wrong position"

let () = Runner.fresh ~size batch correct
