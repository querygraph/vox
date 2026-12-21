open Timers

let show = function
  | Waiting -> "waiting"
  | Running -> "running"
  | Finished -> "finished"

let () =
  let phases = [: Waiting; Running; Finished :] in
  let input = [: 3; 1; 2 :] in
  let left = timers input in
  let results = Iarray.mapi (fun i state ->
    update (Iarray.get left i = 0) state) phases in
  assert (Iarray.for_all Fun.id (valid input));
  let rows = Iarray.to_list results in
  assert (closed rows);
  print_endline (String.concat ", " (List.map show rows))
