(* What does the basket cost? [Half] takes half off the next price. *)

type item = Price of int | Half

let most = 10_000
let started total (_ : item list) = 0 <= total && total <= most
let fair (_ : int) (_ : item list) total = 0 <= total && total <= most

let rec full total items =
  match items with
  | [] -> total
  | Price p :: rest -> full (min most (total + max 0 (min most p))) rest
  | Half :: rest -> half total rest
[@@vox.requires started]
[@@vox.ensures fair]

and half total items =
  match items with
  | [] -> total
  | Price p :: rest -> full (min most (total + max 0 (min most p) / 2)) rest
  | Half :: rest -> half total rest
[@@vox.requires started]
[@@vox.ensures fair]

let cost items = full 0 items
