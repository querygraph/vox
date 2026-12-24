type priority = Urgent | Normal | Low
type ticket = { id : int; priority : priority }

let before a b =
  match a.priority, b.priority with
  | Urgent, _ | Normal, (Normal | Low) | Low, Low -> true
  | Normal, Urgent | Low, (Urgent | Normal) -> false

let rec insert t = function
  | [] -> [ t ]
  | next :: rest -> if before t next then t :: next :: rest else next :: insert t rest

let rec sort = function
  | [] -> []
  | t :: rest -> insert t (sort rest)

(* The rule: each ticket comes before all that follow it. *)
let first t tickets = List.for_all (fun other -> before t other) tickets

let rec sorted = function
  | [] -> true
  | t :: rest -> first t rest && sorted rest

(* What an insertion needs to know. *)
let chain a b c = if before a b && before b c then before a c else true
[@@vox.check]

let further a b tickets = if before a b && first b tickets then first a tickets else true
[@@vox.check]

let inserted a t tickets = first a (insert t tickets) = (before a t && first a tickets)
[@@vox.check]

let stays_sorted t tickets = if sorted tickets then sorted (insert t tickets) else true
[@@vox.check]

let in_order tickets = sorted (sort tickets)
[@@vox.check]

(* No ticket is lost, and none is made up. *)
let one a t tickets = List.mem a (insert t tickets) = (a = t || List.mem a tickets)
[@@vox.check]

let same_tickets a tickets = List.mem a (sort tickets) = List.mem a tickets
[@@vox.check]
