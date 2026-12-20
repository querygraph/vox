let find items i =
  if Shelf.within items i then Some (Shelf.take items i) else None

let available stocks i =
  match find stocks i with
  | Some x -> Shelf.ready x
  | None -> false

let exact stocks i =
  available stocks i =
    (0 <= i && i < Iarray.length stocks && Iarray.get stocks i > 0)
