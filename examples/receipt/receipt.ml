type discount = Half | Off of int
type line = { price : int; discount : discount option; gift : bool }

let sane line =
  line.price >= 0
  && match line.discount with
     | Some (Off n) -> n >= 0
     | Some Half | None -> true

let adds_up line (paid, saved) =
  0 <= paid && paid <= line.price && saved = line.price - paid

(* What the customer pays, and what they save. *)
let bill line =
  match line with
  | { gift = true; price; _ } -> (0, price)
  | { price; discount = Some (Off n); _ } ->
    if n < price then (price - n, n) else (0, price)
  | { price; discount = Some Half; _ } -> (price - price / 2, price / 2)
  | { price; discount = None; _ } -> (price, 0)
[@@vox.requires sane] [@@vox.ensures adds_up]

(* A second discount never replaces the first one. *)
let offer line discount =
  match line with
  | { discount = None; gift = false; _ } ->
    { line with discount = Some discount }
  | _ -> line

let keeps line _ after =
  after.price = line.price
  && (line.discount = None || after.discount = line.discount)

let offer_once line discount = offer line discount
[@@vox.ensures keeps]

let offer_all lines discount =
  Iarray.map (fun line -> offer_once line discount) lines
