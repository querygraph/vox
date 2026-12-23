let ordered (lo : int) hi (_ : int iarray) = lo <= hi

let within (lo : int) hi (_ : int iarray) (_ : int) x =
  lo <= x && x <= hi

let direct (lo : int) hi xs = Iarray.map (fun x -> min hi (max lo x)) xs
[@@vox.requires ordered]
[@@vox.ensures_each within]

let limit pool ~jobs ~grain (lo : int) hi xs =
  Aurox.Parallel.init ~pool ~jobs ~grain (Iarray.length xs)
    (fun i ->
       let x = Iarray.get xs i in
       if x < lo then lo else if x > hi then hi else x + 1)
[@@vox.requires ordered]
[@@vox.same_as direct]

let clipped (lo : int) hi xs =
  Iarray.map (fun x -> if x < lo || hi < x then Some x else None) xs
[@@vox.requires ordered]

let audit (lo : int) hi xs =
  Aurox.Parallel.init ~jobs:8 ~grain:256 (Iarray.length xs)
    (fun i ->
       let x = Iarray.get xs i in
       if lo <= x && x <= hi then None else Some x)
[@@vox.requires ordered]
[@@vox.same_as clipped]
