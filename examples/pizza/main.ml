open Pizza

let say = function
  | Ok { bake; bring_to } -> Printf.printf "Bake %d for table %d\n" bake bring_to
  | Error Nothing_ordered -> print_endline "Nothing ordered"
  | Error (Too_many extra) -> Printf.printf "%d too many\n" extra
  | Error No_table -> print_endline "Which table?"

let () =
  let orders =
    [: { pizzas = 5; table = Some 3 }; { pizzas = 14; table = Some 1 }; { pizzas = 2; table = None } :] in
  Iarray.iter say (accept_all orders);
  Printf.printf "Ready in %d minutes\n" (minutes { pizzas = 5; table = Some 3 })
