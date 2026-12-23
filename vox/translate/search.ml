(* The four searches of the standard library. Each stops at the first position that decides it. *)
open Program

type t = search

let decides = function Any | All -> true | First_index | First_item -> false

(* The answer of the test at which the search stops. *)
let stops_at = function All -> false | First_index | First_item | Any -> true

(* The rule that says what the search looks for. *)
let criterion t = if decides t then Test else First

let library = function First_index -> "Search" | First_item -> "Found" | Any | All -> "Decision"

let output t item =
  match t with
  | Any | All -> bool
  | First_index -> Data ("option", [ int ])
  | First_item -> Data ("option", [ item ])
