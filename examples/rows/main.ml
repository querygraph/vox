let show a =
  print_endline (String.concat " " (List.map string_of_int (Iarray.to_list a)))

let () =
  let image = [: 13; 41; 97; 2; 3; 5; 7; 11 :] in
  show (Rows.number_rows 3 image);
  Aurox.Parallel.with_pool (fun pool ->
    show (Rows.paint pool ~jobs:4 ~grain:1 3 image))
