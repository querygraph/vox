let valid (ids : int iarray) =
  Iarray.for_all (fun x -> 0 <= x && x < max_int) ids

let advances (ids : int iarray) i n =
  0 <= i && i < Iarray.length ids &&
  let old = Iarray.get ids i in
  old < max_int && n = old + 1

let step (ids : int iarray) =
  Iarray.map succ ids
[@@vox.requires valid]
[@@vox.ensures_each advances]

let direct ids =
  if valid ids then Some (step ids) else None

let once ~jobs (ids : int iarray) =
  Aurox.Parallel.init ~jobs ~grain:256 (Iarray.length ids)
    (fun i -> Iarray.get ids i + 1)
[@@vox.requires valid]
[@@vox.ensures_each advances]

let fresh ~jobs ids =
  if valid ids then Some (once ~jobs ids) else None

let batch pool ~jobs ~grain (ids : int iarray) =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length ids)
    (fun i -> Iarray.get ids i + 1)
[@@vox.requires valid]
[@@vox.ensures_each advances]

let next workers ~jobs ~grain ids =
  if valid ids then Some (batch workers ~jobs ~grain ids) else None
