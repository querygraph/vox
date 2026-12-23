(* What is in the basket, and what does it cost? *)

type item = { name : string; cents : int; stock : int }

let on_shelf item = item.stock > 0
let only_stock (_ : item list) kept = List.for_all on_shelf kept

let available items = List.filter on_shelf items
[@@vox.ensures only_stock]

(* Nobody pays more than this at the till. *)
let limit = 1_000_000
let fair (_ : item list) total = 0 <= total && total <= limit

let bill items =
  List.fold_left
    (fun total item -> if 0 <= item.cents && item.cents <= limit - total then total + item.cents else total)
    0 items
[@@vox.invariant fair] [@@vox.ensures fair]

let names items = items |> available |> List.map (fun item -> item.name)
let average items = match List.length items with 0 -> 0 | n -> bill items / n
