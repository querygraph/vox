open Summary

let () =
  let monday = [: 12; -1; 31; 8; -1 :] and tuesday = [: 8; 31; 12 :] in
  let r = extent monday in
  Printf.printf "from %d to %d\n" r.low r.high;
  print_endline (match latest monday with Some n -> "latest " ^ string_of_int n | None -> "no reading");
  Printf.printf "above 30: %b, above 31: %b\n" (alarm 30 monday) (alarm 31 monday);
  Printf.printf "moved: %b\n" (moved r (extent tuesday))
