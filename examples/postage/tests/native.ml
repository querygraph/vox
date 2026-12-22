let check subtotal =
  let expected =
    if subtotal < 0 then None
    else if subtotal <= 4999 then Some 499
    else Some 0 in
  assert (Cart.postage subtotal = expected);
  assert (Cart.handles subtotal)

let () =
  for subtotal = -2048 to 16383 do check subtotal done;
  check min_int;
  check max_int;
  print_endline "18434 postage checks passed"
