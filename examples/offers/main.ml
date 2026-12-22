let () =
  let prices = [: 40; -1; 30; 10; 30 :] in
  let print label = function
    | None -> Printf.printf "%s none\n" label
    | Some n -> Printf.printf "%s %d\n" label n in
  print "position" (Quotes.position 30 prices);
  print "price" (Quotes.price 30 prices);
  print "under 10" (Quotes.price 9 prices);
  match Quotes.withdrawn [: Some 40; None :] with
  | Some None -> print_endline "found a withdrawal"
  | _ -> failwith "expected a withdrawn quote"
