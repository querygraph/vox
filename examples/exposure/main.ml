let () =
  let pixels = [: min_int; 0; 1; 2; 128; 256; max_int :] in
  if Film.calibrated 1 pixels then begin
    let values = Film.develop 1 pixels in
    if values <> Film.direct 1 pixels then failwith "different exposures";
    Iarray.to_list values |> List.map string_of_int |> String.concat " " |> print_endline
  end
