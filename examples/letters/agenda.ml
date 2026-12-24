type event = { start : int; people : int }

(* Two calendars in the order of time become one. *)
let rec merge a b =
  match a, b with
  | [], events | events, [] -> events
  | x :: later_a, y :: later_b ->
    if x.start <= y.start then x :: merge later_a b else y :: merge a later_b

let rec all = function [] -> [] | calendar :: rest -> merge calendar (all rest)

let rec in_order = function
  | x :: (y :: _ as rest) -> x.start <= y.start && in_order rest
  | _ -> true

(* Nothing gets lost, and nothing happens twice. *)
let same_length a b =
  List.length (merge a b) = List.length a + List.length b [@@vox.check]

let same_events (e : event) a b =
  List.mem e (merge a b) = (List.mem e a || List.mem e b) [@@vox.check]

let merged a b =
  not (in_order a && in_order b) || in_order (merge a b) [@@vox.check]

let all_merged calendars =
  not (List.for_all in_order calendars) || in_order (all calendars) [@@vox.check]

(* Are two calendars the same, up to some difference in time? *)
let rec agree near a b =
  match a, b with
  | [], [] -> true
  | x :: a, y :: b -> near x y && agree near a b
  | _ -> false

let same_people a b = a.people = b.people

let agrees_with_itself a = agree same_people a a [@@vox.check]
let either_way a b = agree same_people a b = agree same_people b a [@@vox.check]
let as_long near (a : event list) (b : event list) =
  not (agree near a b) || List.length a = List.length b [@@vox.check]
