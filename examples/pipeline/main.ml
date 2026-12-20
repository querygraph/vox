let () =
  let readings = [Some true; None; Some false] in
  let use_reading = function None -> false | Some x -> x in
  let label x = if x then "off" else "on" in
  let labels = Pipeline.once use_reading label readings in
  assert (Pipeline.keeps_length use_reading readings);
  assert (Pipeline.twice use_reading label readings = labels);
  assert (Pipeline.inverted (Pipeline.defaults false readings) =
          [false; true; true]);
  print_endline (String.concat ", " labels)
