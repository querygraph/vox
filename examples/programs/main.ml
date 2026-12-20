let () =
  let open Shapes in
  let tree = Branch (Leaf "a", Branch (Leaf "b", Leaf "c")) in
  let trees = [: tree; mirror tree; Leaf "d" :] in
  let ends = Aurox.Parallel.init ~jobs:3 ~grain:1 (Iarray.length trees)
    (fun i -> rightmost (Iarray.get trees i)) in
  Iarray.iter print_endline ends
