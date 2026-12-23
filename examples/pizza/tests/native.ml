(* Compare every small order, and the largest and smallest ones, with a direct answer. *)
open Pizza

let () =
  let count = ref 0 in
  let order pizzas table =
    let expected =
      if pizzas <= 0 then Error Nothing_ordered
      else if pizzas > 12 then Error (Too_many (pizzas - 12))
      else match table with None -> Error No_table | Some bring_to -> Ok { bake = pizzas; bring_to } in
    let rounds = match expected with Ok t -> List.length (List.filter (fun i -> i mod 4 = 0) (List.init t.bake Fun.id)) | Error _ -> 0 in
    assert (accept { pizzas; table } = expected);
    assert (minutes { pizzas; table } = 15 * rounds);
    incr count in
  let amounts = [ min_int; min_int + 1; max_int - 1; max_int ] @ List.init 40 (fun i -> i - 10) in
  List.iter (fun n -> List.iter (order n) [ None; Some min_int; Some 0; Some 7; Some max_int ]) amounts;
  Printf.printf "%d orders agree\n" !count
