open Bins

let () =
  let bins = [:
    { count = 3; floor = 1; locked = false };
    { count = 3; floor = 1; locked = true };
    { count = 1; floor = 1; locked = false }
  :] in
  Aurox.Parallel.with_pool (fun pool ->
    let after = batch pool ~jobs:4 ~grain:1 bins in
    Iarray.iteri (fun i b ->
      Printf.printf "%d -> %d\n" (Iarray.get bins i).count b.count) after)
