let () =
  let entries = [: -7; 0; 20; -2; 31 :] in
  let opening = 8 in
  if Ledger.valid opening entries then
    Printf.printf "%d accepted, balance %d\n"
      (Ledger.count entries) (Ledger.total opening entries);
  let deposit = [: 2 :] in
  let high = max_int - 1 in
  if Ledger.valid high deposit then
    Printf.printf "stops at max_int = %b\n" (Ledger.total high deposit = max_int)
