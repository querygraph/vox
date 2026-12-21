let () =
  let samples = [: -12; -8; 3; 8; 11 :] in
  Aurox.Parallel.with_pool (fun pool ->
    let actual = Limiter.limit pool ~jobs:4 ~grain:2 (-8) 8 samples in
    let report = Limiter.audit (-8) 8 samples in
    let show = function None -> "." | Some x -> string_of_int x in
    print_endline (String.concat " " (List.map string_of_int (Iarray.to_list actual)));
    print_endline (String.concat " " (List.map show (Iarray.to_list report))))
