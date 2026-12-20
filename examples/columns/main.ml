let () =
  let rows = ["oak", 4; "elm", 2; "oak", 7] in
  let keys, values = Columns.split rows in
  assert (Columns.aligned rows (keys, values));
  assert (Columns.join keys values = rows);
  Printf.printf "%s = %s\n" (String.concat ", " keys)
    (String.concat ", " (List.map string_of_int values))
