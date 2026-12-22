let pixels (xs : int iarray) =
  Iarray.for_all (fun x -> 0 <= x && x <= 255) xs

let inverted (xs : int iarray) i v =
  0 <= i && i < Iarray.length xs &&
  let x = Iarray.get xs i in
  0 <= x && x <= 255 && v = 255 - x

let loop (xs : int iarray) =
  Iarray.map (fun x -> 255 - x) xs
[@@vox.requires pixels]
[@@vox.ensures_each inverted]

let direct (xs : int iarray) =
  if pixels xs then Some (loop xs) else None

let frame (xs : int iarray) =
  Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length xs)
    (fun i -> 255 - Iarray.get xs i)
[@@vox.requires pixels]
[@@vox.ensures_each inverted]

let fresh (xs : int iarray) =
  if pixels xs then Some (frame xs) else None

let next pool (xs : int iarray) =
  Aurox.Parallel.init ~pool ~jobs:8 ~grain:256 (Iarray.length xs)
    (fun i -> 255 - Iarray.get xs i)
[@@vox.requires pixels]
[@@vox.ensures_each inverted]

let reuse workers (xs : int iarray) =
  if pixels xs then Some (next workers xs) else None
