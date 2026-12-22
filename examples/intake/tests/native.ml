(* Compare each public operation to a list implementation.
   Include empty inputs, signed limits and every possible first failure. *)
let batches choices f =
  let rec visit depth rev =
    let xs = List.rev rev in
    let a = Iarray.of_list xs in
    f xs a;
    if depth = 0 then 1
    else List.fold_left (fun n x -> n + visit (depth - 1) (x :: rev)) 1 choices in
  visit 5 []

let () =
  let values = [min_int; -1; 0; max_int - 1; max_int] in
  let advanced = batches values (fun xs a ->
    let expected =
      if List.mem max_int xs then None else Some (List.map succ xs) in
    assert (Option.map Iarray.to_list (Intake.try_advance a) = expected)) in
  let optional = None :: List.map Option.some values in
  let copied = batches optional (fun xs a ->
    let expected =
      if List.mem None xs then None else Some (List.filter_map Fun.id xs) in
    assert (Option.map Iarray.to_list (Intake.collect a) = expected)) in
  Printf.printf "%d public calls checked\n" (advanced + copied)
