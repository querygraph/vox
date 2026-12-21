let () =
  let bytes = [: 15; 40; 80; 63; 71; 104; 82; 93 :] in
  let pixels = [: 1; 0; 2; -1; 0 :] in
  Aurox.Parallel.with_pool (fun pool ->
    let values = Rgb.gather pool ~jobs:4 ~grain:1 bytes pixels in
    let show = function Some n -> string_of_int n | None -> "-" in
    print_endline (String.concat " " (List.map show (Iarray.to_list values))))
