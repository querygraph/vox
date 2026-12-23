(* Compare the till with a version on integers of any size, at the limits and around zero. *)
open Account

let values = [ min_int; min_int + 1; -2; -1; 0; 1; 2; 30; max_int - 1; max_int ]

let () =
  let count = ref 0 in
  let check price balance frozen =
    let before = { balance; frozen } in
    let paid = (not frozen) && price >= 0 && price <= balance in
    let after = Till.charge price before in
    assert (can_pay price before = paid);
    assert (after = if paid then { balance = balance - price; frozen } else before);
    assert (Till.fair price before after);
    incr count in
  List.iter (fun p -> List.iter (fun b -> List.iter (check p b) [ false; true ]) values) values;
  Printf.printf "%d payments passed\n" !count
