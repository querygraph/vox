let lookup xs i =
  if i >= 0 && i < Iarray.length xs then Some (Iarray.get xs i) else None

let present = function None -> false | Some _ -> true

let exact xs i =
  present (lookup xs i) = (0 <= i && i < Iarray.length xs)

let step = function
  | None -> None
  | Some x -> if x = max_int then None else Some (x + 1)

let advances x =
  match step (Some x) with
  | None -> x = max_int
  | Some y -> y > x

let next xs i =
  match lookup xs i with
  | None -> None
  | Some x -> step (Some x)

let safe xs i =
  let item = lookup xs i in
  match next xs i with
  | None -> (match item with None -> true | Some x -> x = max_int)
  | Some y -> (match item with None -> false | Some x -> y > x)
