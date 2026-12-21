let () =
  let signal = [: 5; 7; 7; 2; 4; 9; 6 :] in
  Aurox.Parallel.with_pool (fun pool ->
    let rises = Edges.reuse pool ~jobs:4 ~grain:2 signal in
    Iarray.iteri (fun i up -> if up then Printf.printf "%d\n" i) rises)
