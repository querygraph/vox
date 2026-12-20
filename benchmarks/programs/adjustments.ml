(* Include saturation in both directions, changes that fit, and
   a suffix with no adjustment. Use Int64 to predict every value. *)
let size = 262_144

let inputs () =
  Iarray.init size (fun i ->
    let offset = (i * 37) mod 997 in
    match i mod 4 with
    | 0 -> max_int - offset
    | 1 -> min_int + offset
    | _ -> offset - 500)

let expected x y =
  let sum = Int64.add (Int64.of_int x) (Int64.of_int y) in
  if sum > Int64.of_int max_int then max_int
  else if sum < Int64.of_int min_int then min_int
  else Int64.to_int sum

let shift direct =
  let a = inputs () in
  let b = Iarray.init (size - 17) (fun i -> (i * 131) mod 2003 - 1001) in
  let reference = Iarray.init size (fun i ->
    expected (Iarray.get a i) (if i < Iarray.length b then Iarray.get b i else 0)) in
  let at i =
    let x = Iarray.get a i in
    if i < Iarray.length b then Adjust.add x (Iarray.get b i) else x in
  fun () ->
    let result = if direct then Iarray.init size at else Adjust.shift a b in
    if Iarray.length result <> size then failwith "length";
    for i = 0 to size - 1 do
      if Iarray.get result i <> Iarray.get reference i then failwith "shift"
    done

let monotone direct =
  let a = inputs () in
  let delta = Sys.opaque_identity 500 in
  let at i =
    let x = Iarray.get a i in
    delta < 0 || Adjust.add x delta >= x in
  fun () ->
    let result = if direct then Iarray.init size at else Adjust.monotone a delta in
    if Iarray.length result <> size || not (Iarray.for_all Fun.id result) then
      failwith "monotone"

let () = Runner.fresh ~size shift monotone
