let begins blank i flag =
  0 <= i && i < Iarray.length blank &&
  flag = (not (Iarray.get blank i) &&
          (i = 0 || Iarray.get blank (i - 1)))

let mark pool blank =
  let out = Array.make (Iarray.length blank) false in
  let _ =
    Aurox.Scheduler.map ~pool ~jobs:8 ~grain:256 (Iarray.length blank)
      (fun lo hi ->
        for i = lo to hi - 1 do
          if Iarray.get blank i then out.(i) <- false
          else if i = 0 then out.(i) <- true
          else out.(i) <- Iarray.get blank (i - 1)
        done)
  in
  Iarray.of_array out
[@@vox.ensures_each begins]

let direct blank =
  Iarray.mapi (fun i space ->
    not space && (i = 0 || Iarray.get blank (i - 1))) blank
[@@vox.ensures_each begins]

let per_item pool blank =
  Aurox.Parallel.init ~pool ~jobs:8 ~grain:256 (Iarray.length blank)
    (fun i -> not (Iarray.get blank i) &&
              (i = 0 || Iarray.get blank (i - 1)))
[@@vox.ensures_each begins]
