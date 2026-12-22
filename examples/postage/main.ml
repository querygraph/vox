let show subtotal =
  match Cart.postage subtotal with
  | None -> print_endline "invalid subtotal"
  | Some fee -> Printf.printf "%d cents\n" fee

let () =
  show (-1);
  show 4999;
  show 5000;
  show max_int
