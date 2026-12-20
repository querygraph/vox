let reserve stock =
  if Shelf.ready stock then Some (Shelf.ship stock) else None

let batch stocks =
  Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length stocks)
    (fun i -> reserve (Shelf.take stocks i))

let correct stocks =
  Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length stocks)
    (fun i ->
      let n = Iarray.get stocks i in
      match reserve (Shelf.take stocks i) with
      | None -> n <= 0
      | Some left -> n > 0 && left = n - 1)
[@@vox.check]

let require stocks =
  Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length stocks)
    (fun i ->
      let n = Shelf.take stocks i in
      if Shelf.ready n then Shelf.ship n
      else if n = 0 then invalid_arg "empty" else invalid_arg "negative")
