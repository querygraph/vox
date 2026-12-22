let () =
  let check n =
    if Radio.limit n <> min 100 (max 0 n) then failwith "wrong volume" in
  check min_int;
  check max_int;
  for n = -5000 to 5000 do check n done;
  print_endline "10003 volume checks passed"
