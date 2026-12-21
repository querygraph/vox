open Parcel

let tickets =
  Empty :: List.concat_map (fun x ->
    [East (x, false); East (x, true); West (false, x); West (true, x)]) [false; true]

let expected = function
  | East (x, _) -> East (x, true)
  | West (_, x) -> West (true, x)
  | Empty -> Empty

let name d = function
  | East (x, _) -> x
  | West (_, x) -> x
  | Empty -> d

let check xs =
  let got = batch xs in
  assert (got = List.map expected xs);
  assert (sent xs && complete got);
  List.iter2 (fun original sealed ->
    if stamped original then assert (original == sealed);
    List.iter (fun d ->
      assert (address d sealed = name d original);
      assert (pick d sealed = name d original);
      assert (pick d original = if stamped original then name d original else d))
      [false; true]) xs got

let rec visit remaining xs =
  check xs;
  if remaining = 0 then 1
  else List.fold_left (fun n p -> n + visit (remaining - 1) (p :: xs)) 1 tickets

let () =
  let values = [None; Some true; Some false] in
  List.iter (fun left -> List.iter (fun right ->
    let answer = match left with None -> right | Some _ -> left in
    assert (priority (left, right) = answer)) values) values;
  let n = visit 5 [] in
  assert (n = 66430);
  Printf.printf "%d batches, both defaults and all nine priorities passed\n" n
