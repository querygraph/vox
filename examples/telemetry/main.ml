let () =
  let show xs =
    match Telemetry.collect xs with
    | None -> print_endline "incomplete"
    | Some readings ->
        Printf.printf "%d readings" (Iarray.length readings);
        Iarray.iter (Printf.printf " %d") readings;
        print_newline () in
  show [: Some 4; Some 0; Some (-3) :];
  show [: Some 4; None; Some (-3) :];
  show [: :]
