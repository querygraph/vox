let show = function
  | None -> print_endline "rejected"
  | Some ns ->
      Printf.printf "accepted %d" (Iarray.length ns);
      Iarray.iter (Printf.printf " %d") ns;
      print_newline ()

let () =
  show (Intake.try_advance [: 1; -3; 8 :]);
  show (Intake.try_advance [: 1; max_int; 8 :]);
  show (Intake.collect [: Some 4; Some 0 :]);
  show (Intake.collect [: Some 4; None :]);
  show (Intake.collect [: :])
