let () =
  let seats = List.fold_left (fun seats n -> Seats.reserve n seats) Seats.Empty [ 14; 3; 27; 8 ] in
  List.iter (fun n -> Printf.printf "seat %d %s\n" n (if Seats.taken n seats then "taken" else "free")) [ 8; 9 ]
