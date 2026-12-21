open Band

let () =
  let r = { start = 8; stop = 11; active = true } in
  let values = [: 7; 8; 9; 10; 11 :] in
  Aurox.Parallel.with_pool (fun pool ->
    let result = batch pool ~jobs:4 ~grain:2 r values in
    print_endline (String.concat " " (List.map string_of_int (Iarray.to_list result))))
