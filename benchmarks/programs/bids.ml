(* Answer the same question using two standard operations on the same
   immutable data. Build the expected price before timing either path. *)
let size = 1024 and width = 1024 and budget = 50

let make i =
  let length, hit =
    match i mod 4 with
    | 0 -> 0, None
    | 1 -> 8, Some 1
    | 2 -> width, Some (width - 1)
    | _ -> width, None in
  let price = i mod (budget + 1) in
  let prices = Iarray.init length (fun j ->
    match hit with
    | Some index when index = j -> price
    | Some index when j > index -> 0
    | _ -> if j mod 3 = 0 then -1 else budget + 1) in
  prices, Option.map (fun _ -> price) hit

let () =
  let task = int_of_string Sys.argv.(3) in
  let samples = Iarray.init size make in
  let find = match task with
    | 0 -> Quotes.price
    | 1 -> (fun limit xs ->
        match Quotes.position limit xs with
        | None -> None
        | Some i -> Some (Iarray.get xs i))
    | _ -> invalid_arg "unknown search" in
  let check i =
    let prices, expected = Iarray.get samples i in
    find budget prices = expected in
  Runner.run ~size ~depth:task ~grain:8 ~failure:"wrong offer" check
