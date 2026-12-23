(* Count through a whole day, and turn the clock by some long and short times. *)
open Clock

let () =
  let time = ref { hours = 0; minutes = 0; seconds = 0 } in
  let next { hours; minutes; seconds } =
    if seconds < 59 then { hours; minutes; seconds = seconds + 1 }
    else if minutes < 59 then { hours; minutes = minutes + 1; seconds = 0 }
    else { hours = hours + 1; minutes = 0; seconds = 0 } in
  for s = 0 to day - 1 do
    assert (time_of s = !time);
    assert (since_midnight !time = s);
    time := next !time
  done;
  assert (!time = { hours = 24; minutes = 0; seconds = 0 });
  let turns = [ 0; 1; 59; 3600; day - 1; day; (7 * day) + 5; max_int - day ] in
  let hand by now = List.fold_left (fun now _ -> if now = day - 1 then 0 else now + 1) now (List.init (by mod day) Fun.id) in
  List.iter (fun by -> List.iter (fun now -> assert (later ~by now = hand by now)) [ 0; 43200; day - 1 ]) turns;
  Printf.printf "%d seconds agree\n" day
