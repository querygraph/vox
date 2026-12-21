open Quota

let () =
  Aurox.Parallel.with_pool (fun pool ->
    let limits = [: -1; 0; 1; 3 :] in
    let result = batch pool ~jobs:4 ~grain:1 limits in
    Iarray.iter (fun q -> Printf.printf "%d/%d\n" q.used q.limit) result)
