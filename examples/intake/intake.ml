let valid (xs : int iarray) =
  Iarray.for_all (fun x -> x < max_int) xs

let later (xs : int iarray) i n =
  0 <= i && i < Iarray.length xs && Iarray.get xs i < n

let advance (xs : int iarray) = Iarray.map succ xs
[@@vox.requires valid]
[@@vox.ensures_each later]

let try_advance (xs : int iarray) =
  if valid xs then Some (advance xs) else None

let present (xs : int option iarray) =
  Iarray.for_all (fun x -> Option.is_some x) xs

let original (xs : int option iarray) i v =
  0 <= i && i < Iarray.length xs &&
  match Iarray.get xs i with None -> false | Some n -> n = v

let copy (xs : int option iarray) =
  Iarray.map (fun x -> Option.get x) xs
[@@vox.requires present]
[@@vox.ensures_each original]

let collect (xs : int option iarray) =
  if present xs then Some (copy xs) else None
