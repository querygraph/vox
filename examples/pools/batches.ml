let bump = function
  | None -> None
  | Some x -> if x < max_int then Some (x + 1) else None

let batch readings =
  Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length readings)
    (fun i -> bump (Iarray.get readings i))

let repeat pool readings =
  Aurox.Parallel.init ~pool ~jobs:8 ~grain:256 (Iarray.length readings)
    (fun i -> bump (Iarray.get readings i))

let correct readings =
  Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length readings)
    (fun i ->
      let item = Iarray.get readings i in
      match bump item with
      | None -> (match item with None -> true | Some x -> x = max_int)
      | Some y -> (match item with None -> false | Some x -> y = x + 1))

let verify_batch pool readings =
  Aurox.Parallel.init ~pool ~jobs:8 ~grain:256 (Iarray.length readings)
    (fun i ->
      let item = Iarray.get readings i in
      match bump item with
      | None -> (match item with None -> true | Some x -> x = max_int)
      | Some y -> (match item with None -> false | Some x -> y = x + 1))

let require pool readings =
  Aurox.Parallel.init ~pool ~jobs:8 ~grain:256 (Iarray.length readings)
    (fun i ->
      match Iarray.get readings i with
      | None -> invalid_arg "missing"
      | Some x -> if x < max_int then x + 1 else invalid_arg "limit")
