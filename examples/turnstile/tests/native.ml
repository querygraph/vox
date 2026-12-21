(* Apply a signed change in a wider integer type, then clamp.
   This calculation does not use either implementation's guard. *)
let checked = ref 0

let check capacity initial events =
  if not (Gate.valid capacity initial events) then failwith "rejected input";
  let room = Int64.of_int capacity in
  let next n enter =
    let delta = if enter then 1L else -1L in
    Int64.max 0L (Int64.min room (Int64.add n delta)) in
  let expected = List.fold_left next (Int64.of_int initial) (Iarray.to_list events) in
  let loop = Gate.count capacity initial events in
  let fold = Gate.accumulate capacity initial events in
  if loop <> fold || Int64.of_int loop <> expected then failwith "wrong occupancy";
  incr checked

let () =
  for length = 0 to 9 do
    for bits = 0 to (1 lsl length) - 1 do
      let events = Iarray.init length (fun i -> bits land (1 lsl i) <> 0) in
      for capacity = 0 to 5 do
        for initial = 0 to capacity do check capacity initial events done
      done;
      List.iter (fun i -> check max_int i events) [0; max_int - 1; max_int]
    done
  done;
  check 100 53 (Iarray.init 262_144 (fun i -> i mod 5 < 3));
  if Gate.valid 2 3 [: :] || Gate.valid 2 (-1) [: :] then failwith "domain";
  Printf.printf "%d pairs of occupancy counts passed\n" !checked
