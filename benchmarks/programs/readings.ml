(* Each timed call includes creating and joining fresh workers. *)
let size = 262_144

let peaks direct =
  let left = Iarray.init size (fun i -> (i * 37) mod 997) in
  let right = Iarray.init (size - 17) (fun i -> (i * 131) mod 991) in
  let expected = Iarray.init size (fun i ->
    if i >= Iarray.length right then Iarray.get left i
    else max (Iarray.get left i) (Iarray.get right i)) in
  let peak i =
    let x = Iarray.get left i in
    if i < Iarray.length right then
      let y = Iarray.get right i in
      if x < y then y else x
    else x in
  fun () ->
    let values = if direct then Iarray.init size peak else Samples.peaks left right in
    if Iarray.length values <> size then failwith "length";
    for i = 0 to size - 1 do
      if Iarray.get values i <> Iarray.get expected i then failwith "peak"
    done

let reject direct =
  let readings = Iarray.init size (fun i ->
    if i = 3 * size / 4 then -1 else if i = size - 1 then max_int else i) in
  let check i =
    let x = Iarray.get readings i in
    if x < 0 then invalid_arg "negative reading"
    else if x = max_int then invalid_arg "missing reading"
    else x in
  fun () ->
    match if direct then Iarray.init size check else Samples.accept readings with
    | _ -> failwith "failure lost"
    | exception Invalid_argument message ->
        if message <> "negative reading" then failwith "wrong failure"

let () = Runner.fresh ~size peaks reject
