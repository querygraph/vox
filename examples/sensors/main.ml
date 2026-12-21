open Gauge

let () =
  let input = [: {station = 9; level = -4}; {station = 7; level = 25} :] in
  Aurox.Parallel.with_pool (fun pool ->
    let rows = Survey.batch pool ~jobs:4 ~grain:1 input in
    Iarray.iter (fun r -> Printf.printf "%d %d\n" r.station r.level) rows)
