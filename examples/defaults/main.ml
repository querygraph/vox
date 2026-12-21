let () =
  let values = [: None; Some 42; Some 0; None :] in
  Aurox.Parallel.with_pool (fun pool ->
    let show f =
      let output = f pool ~jobs:4 ~grain:1 10 values in
      print_endline (String.concat " " (List.map string_of_int (Iarray.to_list output)))
    in
    show Config.fill;
    show Config.select)
