let () =
  let pixels = [: min_int; 0; 1; 128; 255; max_int :] in
  let result = Negative.direct pixels in
  Aurox.Parallel.with_pool (fun pool ->
    if result <> Negative.batch pool ~jobs:4 ~grain:2 pixels then
      failwith "different negative");
  Iarray.to_list result |> List.map string_of_int |> String.concat " " |> print_endline
