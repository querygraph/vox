let show values =
  Iarray.to_list values |> List.map string_of_int |> String.concat " " |> print_endline

let () =
  Aurox.Parallel.with_pool (fun pool ->
    let advance values =
      if Counters.usable values then
        show (Counters.batch pool ~jobs:4 ~grain:2 values)
      else print_endline "would overflow" in
    advance [: 3; 1; 4 :];
    advance [: 3; max_int; 4 :]);
  let read values =
    if Counters.present values then show (Counters.extract values)
    else print_endline "missing counter" in
  read [: Some 7; Some 8 :];
  read [: Some 7; None :]
