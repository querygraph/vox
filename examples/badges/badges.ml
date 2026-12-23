(* Print a name badge for every guest. *)

type guest = { name : string; company : string option; visits : int }
type badge = { title : string; initial : char; stars : int }

let title guest =
  if guest.name <> "" then guest.name
  else match guest.company with Some c when c <> "" -> c | _ -> "Guest"

(* What the printer needs. *)
let printable _ badge =
  String.length badge.title > 0
  && badge.initial = badge.title.[0]
  && 0 <= badge.stars && badge.stars <= 3

let badge guest =
  let title = title guest in
  { title; initial = title.[0]; stars = max 0 (min 3 guest.visits) }
[@@vox.ensures printable]

let badges guests = Iarray.map badge guests

let greeting guest = if guest.visits > 0 then "Welcome back" else "Welcome"
let one_line guest = String.length (greeting guest) <= 12 [@@vox.check]
