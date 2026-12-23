(* Compare every basket of up to four items with a loop. *)
open Basket

let items =
  List.concat_map (fun cents -> [ { name = "in"; cents; stock = 1 }; { name = "out"; cents; stock = 0 } ])
    [ min_int; -1; 0; 1; 999_999; 1_000_000; max_int ]

let rec baskets n = if n = 0 then [ [] ] else [] :: List.concat_map (fun rest -> List.map (fun x -> x :: rest) items) (baskets (n - 1))

let () =
  let count = ref 0 in
  let compare_ basket =
    let total = ref 0 and kept = ref [] in
    let visit item =
      if item.stock > 0 then kept := item :: !kept;
      if item.cents >= 0 && !total + item.cents >= 0 && !total + item.cents <= 1_000_000 then total := !total + item.cents in
    List.iter visit basket;
    assert (bill basket = !total && available basket = List.rev !kept);
    incr count in
  List.iter compare_ (List.sort_uniq compare (baskets 4));
  Printf.printf "%d baskets\n" !count
