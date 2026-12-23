(* Compare every line with a table that says what is off, up to a price of 40. *)
open Receipt

let off price = function
  | None -> 0
  | Some Half -> price / 2
  | Some (Off n) -> min n price

let () =
  let count = ref 0 in
  let discounts = None :: Some Half :: List.init 45 (fun n -> Some (Off n)) in
  let check price gift discount =
    let line = { price; discount; gift } in
    let saved = if gift then price else off price discount in
    assert (sane line);
    assert (bill line = (price - saved, saved));
    assert (adds_up line (bill line));
    List.iter (fun next ->
      let after = offer_once line next in
      let expected = if gift || discount <> None then line else { line with discount = Some next } in
      assert (after = expected)) [ Half; Off 0; Off 7 ];
    incr count in
  for price = 0 to 40 do
    List.iter (fun gift -> List.iter (check price gift) discounts) [ true; false ]
  done;
  let largest = { price = max_int; discount = Some (Off max_int); gift = false } in
  assert (bill largest = (0, max_int));
  assert (bill { largest with discount = Some Half } = (max_int - max_int / 2, max_int / 2));
  assert (not (sane { largest with discount = Some (Off (-1)) }));
  assert (not (sane { largest with price = -1 }));
  Printf.printf "%d lines agree\n" !count
