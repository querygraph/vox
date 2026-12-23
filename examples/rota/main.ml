open Rota

let rota = [ { name = "Ines"; hours = 8 }; { name = "Omar"; hours = 6 } ]

let () =
  if staffed rota then print_endline (opener rota).name;
  Printf.printf "%d hours on day 12\n" (shift 12)
