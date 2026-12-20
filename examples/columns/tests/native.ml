let check rows =
  let keys, values = Columns.split rows in
  assert (keys = List.map fst rows);
  assert (values = List.map snd rows);
  assert (Columns.aligned rows (keys, values));
  assert (Columns.join keys values = rows)

let rec generate depth rows =
  check rows;
  if depth = 0 then 1
  else
    List.fold_left (fun total entry -> total + generate (depth - 1) (entry :: rows))
      1 ["a", false; "b", true; "a", true; "b", false]

let () =
  let n = generate 7 [] in
  check (List.init 1024 (fun i -> string_of_int (i mod 31), i));
  assert (not (Columns.aligned ["a", true] (["a"], [])));
  assert (not (Columns.aligned ["a", true] ([], [true])));
  Printf.printf "%d short tables and 1024 ordered rows passed\n" n
