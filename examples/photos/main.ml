let () =
  Aurox.Parallel.with_pool (fun pool ->
    let show xs =
      match Photos.reuse pool xs with
      | None -> print_endline "invalid frame"
      | Some ys ->
          Printf.printf "negative";
          Iarray.iter (Printf.printf " %d") ys;
          print_newline () in
    show [: 0; 128; 255 :];
    show [: -1; 128; 255 :];
    show [: 255; 127; 0 :])
