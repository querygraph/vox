let () =
  let readings = Iarray.of_list [max_int; 20; min_int] in
  let deltas = Iarray.of_list [1; 22; -1] in
  let result = Adjust.shift readings deltas in
  Printf.printf "middle %d, ends saturated %b, no half %b\n"
    (Window.get result 1 2 0 (-1))
    (Iarray.get result 0 = max_int && Iarray.get result 2 = min_int)
    (Share.indivisible 1)
