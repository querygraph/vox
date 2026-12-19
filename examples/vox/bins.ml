module Count = Aurox.Histogram.Make (Aurox.Scheduler.Pooled)

let () =
  let counts = Count.count ~jobs:4 ~grain:2 "mississippi" in
  Iarray.iteri (fun i n ->
    if n > 0 then Printf.printf "%c %d\n" (Char.chr i) n
  ) counts
