let () =
  Aurox.Parallel.with_pool (fun pool ->
    let readings = Iarray.of_list [None; Some 41; Some max_int] in
    let counts = Dial.batch pool ~jobs:4 ~grain:1 readings in
    Printf.printf "%d %d %b\n" (Iarray.get counts 0) (Iarray.get counts 1)
      (Iarray.get counts 2 = max_int);
    let keys = Iarray.of_list [Some 1; None; Some 3] in
    let values = Dial.sample pool ~jobs:4 ~grain:1 counts (-1) keys in
    Iarray.iter (Printf.printf "%d\n") values;
    match Dial.strict pool ~jobs:4 ~grain:1 readings with
    | _ -> failwith "expected a missing reading"
    | exception Invalid_argument message -> print_endline message)
