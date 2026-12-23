open Basket

let basket =
  [ { name = "bread"; cents = 320; stock = 12 }; { name = "figs"; cents = 450; stock = 0 };
    { name = "olives"; cents = 580; stock = 3 } ]

let () =
  List.iter print_endline (names basket);
  Printf.printf "%d cents\n" (bill (available basket))
