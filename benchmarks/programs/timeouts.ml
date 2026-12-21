(* The values exercise both sides of zero and both signed limits.
   Compute the reference with a wider subtraction before timing. *)
let size = 262_144

let inputs () =
  Iarray.init size (fun i ->
    match i mod 16 with
    | 0 -> min_int
    | 1 -> max_int
    | 2 -> 0
    | 3 -> 1
    | _ -> 37 * i mod 1009 - 500)

let timers direct =
  let xs = inputs () in
  let expected = Iarray.map (fun n ->
    Int64.to_int (Int64.max 0L (Int64.pred (Int64.of_int n)))) xs in
  let at i = Timers.left (Iarray.get xs i) in
  fun () ->
    let result = if direct then Iarray.init size at else Timers.timers xs in
    if Iarray.length result <> size then failwith "length";
    for i = 0 to size - 1 do
      if Iarray.get result i <> Iarray.get expected i then failwith "countdown"
    done

let valid direct =
  let xs = inputs () in
  let at i =
    let n = Iarray.get xs i in
    let t = Timers.left n in
    if Timers.running n then t >= 0 && t < n else t = 0 in
  fun () ->
    let result = if direct then Iarray.init size at else Timers.valid xs in
    if Iarray.length result <> size || not (Iarray.for_all Fun.id result) then
      failwith "invalid clock"

let () = Runner.fresh ~size timers valid
