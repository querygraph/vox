type order = { pizzas : int; table : int option }
type problem = Nothing_ordered | Too_many of int | No_table
type ticket = { bake : int; bring_to : int }

let most = 12

let check_pizzas n =
  if n <= 0 then Error Nothing_ordered
  else if n > most then Error (Too_many (n - most))
  else Ok n

(* Every rejected order gets a reason, and every ticket is a real order. *)
let explains order answer =
  match answer with
  | Ok ticket ->
    ticket.bake = order.pizzas && 0 < ticket.bake && ticket.bake <= most
    && order.table = Some ticket.bring_to
  | Error Nothing_ordered -> order.pizzas <= 0
  | Error (Too_many extra) -> order.pizzas > most && extra = order.pizzas - most
  | Error No_table -> order.table = None

let accept order =
  Result.bind (check_pizzas order.pizzas) (fun bake ->
    Option.to_result ~none:No_table order.table
    |> Result.map (fun bring_to -> { bake; bring_to }))
[@@vox.ensures explains]

(* An oven takes four at a time, and each round takes a quarter of an hour. *)
let minutes order =
  let rounds n = (n + 3) / 4 in
  let time ticket = rounds ticket.bake * 15 in
  accept order |> Result.fold ~ok:time ~error:(fun _ -> 0)

let ready_in_time order = minutes order <= 45
[@@vox.check]

let accept_all orders = Iarray.map accept orders
