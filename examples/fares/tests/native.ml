let check age =
  let answer =
    if age < 0 then None
    else if age <= 11 then Some 0
    else if age >= 65 then Some 100
    else Some 250 in
  assert (Gate.buy age = answer);
  assert (Gate.allowed age)

let () =
  for age = -1000 to 10_000 do check age done;
  check min_int;
  check max_int;
  print_endline "11003 fares checked"
