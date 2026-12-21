let show a =
  print_endline (String.concat " " (List.map string_of_int (Iarray.to_list a)))

let () =
  let input = [: min_int; -2; 0; 20; 99; 100; 101; max_int :] in
  Aurox.Parallel.with_pool (fun pool ->
    show (Levels.normalize pool ~jobs:4 ~grain:1 input);
    show (Levels.invert pool ~jobs:4 ~grain:1 input))
