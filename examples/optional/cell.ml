let inside (xs : int option iarray) i = i >= 0 && i < Iarray.length xs

let same (xs : int option iarray) i j =
  if inside xs i && inside xs j then
    let a = Iarray.get xs i in
    let b = Iarray.get xs j in
    i <> j ||
    (match a with
     | None -> (match b with None -> true | Some _ -> false)
     | Some x -> (match b with None -> false | Some y -> x = y))
  else true
[@@vox.check]
