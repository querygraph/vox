open Shift

let expected = function
  | Desk (name, true) | Field (true, name) -> Some name
  | Desk (_, false) | Field (false, _) | Vacant -> None

let choices =
  Vacant :: List.concat_map (fun n ->
    [Desk (n, false); Desk (n, true); Field (true, n); Field (false, n)]) [1; 2]

let check jobs =
  let names = List.filter_map expected jobs in
  let next = match names with [] -> None | x :: _ -> Some x in
  assert (collect jobs = names && scan jobs = next && all jobs = next)

let rec visit depth jobs =
  check jobs;
  if depth = 0 then 1
  else List.fold_left (fun n j -> n + visit (depth - 1) (j :: jobs)) 1 choices

let () =
  List.iter (fun job ->
    assert (select job = expected job && eligible job);
    if present job then assert (released job = should_run job)) choices;
  let n = visit 5 [] in
  assert (n = 66430);
  let blocked = List.init 8192 (fun i -> Field (false, i)) in
  check blocked;
  check (blocked @ [Desk (8192, true)]);
  Printf.printf "%d short queues and two long waits passed\n" n
