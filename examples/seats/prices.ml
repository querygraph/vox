type item = { price : int; paid : bool }

let rec insert item = function
  | [] -> [ item ]
  | next :: rest -> if item.price <= next.price then item :: next :: rest else next :: insert item rest

let rec sort = function
  | [] -> []
  | item :: rest -> insert item (sort rest)

(* Compare each item with the next one only. *)
let rec sorted = function
  | [] | [ _ ] -> true
  | a :: b :: rest -> a.price <= b.price && sorted (b :: rest)

let stays_sorted item items = if sorted items then sorted (insert item items) else true
[@@vox.check]

let in_order items = sorted (sort items)
[@@vox.check]

let one item new_ items = List.mem item (insert new_ items) = (item = new_ || List.mem item items)
[@@vox.check]

let same_items item items = List.mem item (sort items) = List.mem item items
[@@vox.check]
