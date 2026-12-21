let () =
  let counts = Iarray.of_list [41; max_int; min_int] in
  let display values =
    Printf.printf "%d %b %b\n" (Iarray.get values 0)
      (Iarray.get values 1 = max_int)
      (Iarray.get values 2 = min_int + 1) in
  display (Panel.press counts);
  Aurox.Parallel.with_pool (fun pool ->
    display (Panel.again pool ~jobs:4 ~grain:1 counts))
