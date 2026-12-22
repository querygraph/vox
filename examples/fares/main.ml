let () =
  List.iter (fun age ->
    match Gate.buy age with
    | None -> print_endline "invalid age"
    | Some price -> Printf.printf "%d cents\n" price)
    [-1; 11; 12; 65]
