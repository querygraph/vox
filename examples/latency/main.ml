let report label = function
  | None -> Printf.printf "%s none\n" label
  | Some i -> Printf.printf "%s at %d\n" label i

let () =
  let times = [: 12; 50; 51; 80; 51 :] in
  report "over 50" (Timings.slow 50 times);
  report "over 80" (Timings.slow 80 times);
  report "clock error" (Timings.clock_error [: 1; -3; -4 :]);
  report "missing" (Timings.missing [: Some 0; Some 3; None; None :])
