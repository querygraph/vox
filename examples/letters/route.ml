type letter = { house : int; urgent : bool }

(* Deal the letters into two piles. *)
let rec deal = function
  | [] -> [], []
  | letter :: rest -> let left, right = deal rest in letter :: right, left

let rec merge a b =
  match a, b with
  | [], letters | letters, [] -> letters
  | x :: more, y :: others ->
    if x.house <= y.house then x :: merge more b else y :: merge a others

let rec sort letters =
  match letters with
  | [] | [ _ ] -> letters
  | _ -> let left, right = deal letters in merge (sort left) (sort right)

let rec in_order = function
  | first :: (next :: _ as rest) -> first.house <= next.house && in_order rest
  | _ -> true

let merge_keeps_order a b =
  not (in_order a && in_order b) || in_order (merge a b) [@@vox.check]

let sort_puts_in_order letters = in_order (sort letters) [@@vox.check]

let deal_keeps_all (letters : letter list) =
  let left, right = deal letters in
  List.length left + List.length right = List.length letters
[@@vox.check]

let merge_keeps_all a b =
  List.length (merge a b) = List.length a + List.length b [@@vox.check]

let sort_keeps_all letters =
  List.length (sort letters) = List.length letters [@@vox.check]
