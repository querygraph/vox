(* Separate absent inputs, upper limits and ordinary results. Compare every
   output to an independently computed int64 result or Boolean. *)
let size = 262_144

let inputs () =
  Iarray.init size (fun i ->
    match i mod 16 with
    | 0 | 1 | 2 -> None
    | 3 -> Some max_int
    | 4 -> Some min_int
    | _ -> Some ((37 * i mod 1009) - 500))

let increment = function
  | None -> None
  | Some x ->
      let z = Int64.succ (Int64.of_int x) in
      if z > Int64.of_int max_int then None else Some (Int64.to_int z)

let bump direct =
  let xs = inputs () in
  let expected = Iarray.map increment xs in
  let at i = Readings.bump (Iarray.get xs i) in
  fun () ->
    let result = if direct then Iarray.init size at else Readings.batch xs in
    if Iarray.length result <> size then failwith "length";
    for i = 0 to size - 1 do
      if Iarray.get result i <> Iarray.get expected i then failwith "increment"
    done

let correct direct =
  let xs = inputs () in
  let at i =
    let item = Iarray.get xs i in
    match Readings.bump item with
    | None -> (match item with None -> true | Some x -> x = max_int)
    | Some y -> (match item with None -> false | Some x -> y = x + 1) in
  fun () ->
    let result = if direct then Iarray.init size at else Readings.correct xs in
    if Iarray.length result <> size || not (Iarray.for_all Fun.id result) then
      failwith "correct"

let () = Runner.fresh ~size bump correct
