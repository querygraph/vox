let () =
  let names = Iarray.of_list ["ink"; "paper"; "clips"] in
  let stocks = Iarray.of_list [4; 0; 1] in
  let orders = Dispatch.batch stocks in
  Iarray.iteri (fun i value ->
    match Catalog.find names i, value with
    | Some item, Some left -> Printf.printf "%s, %d left\n" item left
    | Some item, None -> Printf.printf "%s unavailable\n" item
    | None, _ -> invalid_arg "unknown item")
    orders
