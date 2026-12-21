let marked (limit : int) values i hot =
  0 <= i && i < Iarray.length values &&
  hot = (Iarray.get values i > limit)

let scan pool ~jobs ~grain (limit : int) values =
  let mask = Array.make (Iarray.length values) false in
  let _ =
    Aurox.Scheduler.map ~pool ~jobs ~grain (Iarray.length values)
      (fun lo hi ->
        for i = lo to hi - 1 do
          mask.(i) <- Iarray.get values i > limit
        done)
  in
  Iarray.of_array mask
[@@vox.ensures_each marked]

let fixed pool (limit : int) values =
  let mask = Array.make (Iarray.length values) false in
  let _ =
    Aurox.Scheduler.map ~pool ~jobs:8 ~grain:256 (Iarray.length values)
      (fun lo hi ->
        for i = lo to hi - 1 do
          mask.(i) <- Iarray.get values i > limit
        done)
  in
  Iarray.of_array mask
[@@vox.ensures_each marked]

let tiles ~grain (limit : int) values =
  let mask = Array.make (Iarray.length values) false in
  let _ =
    Aurox.Scheduler.map ~jobs:4 ~grain (Iarray.length values)
      (fun lo hi ->
        for i = lo to hi - 1 do
          mask.(i) <- Iarray.get values i > limit
        done)
  in
  Iarray.of_array mask
[@@vox.ensures_each marked]

let items ~jobs ~grain (limit : int) values =
  Aurox.Parallel.init ~jobs ~grain (Iarray.length values)
    (fun i -> Iarray.get values i > limit)
[@@vox.ensures_each marked]

let direct (limit : int) values =
  Iarray.map (fun x -> x > limit) values
[@@vox.ensures_each marked]
