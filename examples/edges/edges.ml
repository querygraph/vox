let direct (xs : int iarray) =
  Iarray.mapi (fun i x -> i > 0 && x > Iarray.get xs (i - 1)) xs

let serial (xs : int iarray) =
  let out = Array.make (Iarray.length xs) false in
  for i = 0 to Iarray.length xs - 1 do
    if i = 0 then out.(i) <- false
    else out.(i) <- Iarray.get xs (i - 1) < Iarray.get xs i
  done;
  Iarray.of_array out
[@@vox.same_as direct]

let fresh (xs : int iarray) =
  let out = Array.make (Iarray.length xs) false in
  let _ = Aurox.Scheduler.map ~jobs:8 ~grain:256 (Iarray.length xs)
    (fun lo hi ->
      for i = lo to hi - 1 do
        if i = 0 then out.(i) <- false
        else out.(i) <- Iarray.get xs (i - 1) < Iarray.get xs i
      done) in
  Iarray.of_array out
[@@vox.same_as direct]

let reuse pool ~jobs ~grain (xs : int iarray) =
  let out = Array.make (Iarray.length xs) false in
  let _ = Aurox.Scheduler.map ~pool ~jobs ~grain (Iarray.length xs)
    (fun lo hi ->
      for i = lo to hi - 1 do
        if i = 0 then out.(i) <- false
        else out.(i) <- Iarray.get xs (i - 1) < Iarray.get xs i
      done) in
  Iarray.of_array out
[@@vox.same_as serial]
