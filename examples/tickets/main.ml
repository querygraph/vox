let () =
  Aurox.Parallel.with_pool (fun workers ->
    let show jobs grain ids =
      match Tickets.next workers ~jobs ~grain ids with
      | None -> print_endline "rejected data"
      | Some xs ->
          Printf.printf "accepted";
          Iarray.iter (Printf.printf " %d") xs;
          print_newline ()
      | exception Invalid_argument why -> print_endline why in
    show 0 0 [: max_int :];
    show 0 0 [: :];
    show 4 0 [: 0; 9 :];
    show 4 1 [: 0; 9 :])
