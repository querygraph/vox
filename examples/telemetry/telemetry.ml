let complete (xs : int option iarray) =
  Iarray.for_all (fun reading -> Option.is_some reading) xs

let same (xs : int option iarray) i value =
  0 <= i && i < Iarray.length xs &&
  match Iarray.get xs i with
  | None -> false
  | Some reading -> value = reading

let unpack (xs : int option iarray) =
  Iarray.map (fun x -> Option.get x) xs
[@@vox.requires complete]
[@@vox.ensures_each same]

let direct (xs : int option iarray) =
  if complete xs then Some (unpack xs) else None

let gather (xs : int option iarray) =
  Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length xs)
    (fun i -> Option.get (Iarray.get xs i))
[@@vox.requires complete]
[@@vox.ensures_each same]

let collect (xs : int option iarray) =
  if complete xs then Some (gather xs) else None
