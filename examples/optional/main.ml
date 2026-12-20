let show = function None -> "absent" | Some x -> string_of_int x

let () =
  let xs = Iarray.of_list [41; max_int] in
  Printf.printf "%s, %s, %s\n"
    (show (Lookup.next xs 0)) (show (Lookup.next xs 1)) (show (Lookup.next xs 2));
  let data = Iarray.of_list [Some 41; None; Some max_int] in
  let answers = Readings.batch data in
  Iarray.iter (fun item -> print_endline (show item)) answers
