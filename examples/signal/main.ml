let show a =
  print_endline (String.concat " " (List.map string_of_int (Iarray.to_list a)))

let () =
  let input = [: min_int; -101; -60; 80; 101; 100; -100; max_int :] in
  Aurox.Parallel.with_pool (fun pool ->
    show (Signal.before pool ~jobs:4 ~grain:1 input);
    show (Signal.after pool ~jobs:4 ~grain:1 input))
