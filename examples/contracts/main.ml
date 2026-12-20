let () =
  let values = Iarray.of_list [16; 31; 63] in
  let result = Counts.batch values in
  match Index.find result 1 with
  | Some x -> Printf.printf "%d\n" (Rate.saturate x)
  | None -> print_endline "missing"
