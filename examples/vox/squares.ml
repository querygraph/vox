module P = Aurox.Parallel

let () =
  let a = P.init ~jobs:4 ~grain:3 10 (fun i -> i * i) in
  Iarray.iteri (fun i x -> Printf.printf "%d -> %d\n" i x) a;
  Printf.printf "sum = %d\n" (Iarray.fold_left ( + ) 0 a)
