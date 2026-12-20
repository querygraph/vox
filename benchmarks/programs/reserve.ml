(* Reserve one item in every position. The direct traversal calls
   the same stock library and the same ordinary reserve function. *)
let size = 262_144

let inputs () =
  Iarray.init size (fun i ->
    match i mod 16 with
    | 0 | 1 | 2 -> 0
    | 3 -> min_int
    | 4 -> max_int
    | _ -> 1 + (37 * i mod 1009))

let reserve direct =
  let xs = inputs () in
  let expected = Iarray.map (fun n -> if n > 0 then Some (n - 1) else None) xs in
  let at i = Dispatch.reserve (Shelf.take xs i) in
  fun () ->
    let result = if direct then Iarray.init size at else Dispatch.batch xs in
    if Iarray.length result <> size then failwith "length";
    for i = 0 to size - 1 do
      if Iarray.get result i <> Iarray.get expected i then failwith "wrong count"
    done

let check direct =
  let xs = inputs () in
  let at i =
    let n = Iarray.get xs i in
    match Dispatch.reserve (Shelf.take xs i) with
    | None -> n <= 0
    | Some left -> n > 0 && left = n - 1 in
  fun () ->
    let result = if direct then Iarray.init size at else Dispatch.correct xs in
    if Iarray.length result <> size || not (Iarray.for_all Fun.id result) then
      failwith "wrong update"

let () = Runner.fresh ~size reserve check
