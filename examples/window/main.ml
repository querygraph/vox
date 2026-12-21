let print xs =
  Iarray.to_list xs |> List.map string_of_int |> String.concat " " |> print_endline

let () =
  let xs = [: -6; 11; 35; -9; 8 :] in
  print (Window.clamp xs);
  print (Window.recent 3 xs);
  print (Window.positions 3 xs);
  Aurox.Parallel.with_pool (fun pool ->
    print (Window.together pool ~jobs:4 ~grain:2 3 xs))
