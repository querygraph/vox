(* The house numbers up to this one, and those after it. *)
let up_to (door : int) doors = List.filter (fun d -> d <= door) doors
let after (door : int) doors = List.filter (fun d -> d > door) doors

let none_after (door : int) doors = List.for_all (fun d -> d <= door) doors
let all_after (door : int) doors = List.for_all (fun d -> d > door) doors
let among (doors : int list) some = List.for_all (fun d -> List.mem d doors) some

let rec in_order (doors : int list) =
  match doors with
  | first :: (next :: _ as rest) -> first <= next && in_order rest
  | _ -> true

(* What the two halves have. *)
let up_to_ends (door : int) doors = none_after door (up_to door doors) [@@vox.check]
let after_starts (door : int) doors = all_after door (after door doors) [@@vox.check]
let up_to_has (door : int) d doors =
  List.mem d (up_to door doors) = (d <= door && List.mem d doors) [@@vox.check]
let after_has (door : int) d doors =
  List.mem d (after door doors) = (d > door && List.mem d doors) [@@vox.check]

(* Some of these doors have the same limits as all of them. *)
let one_ends (door : int) d doors =
  not (List.mem d doors && none_after door doors) || d <= door [@@vox.check]
let one_starts (door : int) d doors =
  not (List.mem d doors && all_after door doors) || d > door [@@vox.check]
let some_end (door : int) doors some =
  not (among doors some && none_after door doors) || none_after door some [@@vox.check]
let some_start (door : int) doors some =
  not (among doors some && all_after door doors) || all_after door some [@@vox.check]
let among_up_to (door : int) doors some =
  not (among (up_to door doors) some) || among (door :: doors) some [@@vox.check]
let among_after (door : int) doors some =
  not (among (after door doors) some) || among (door :: doors) some [@@vox.check]

(* Putting the halves together. *)
let join_has (d : int) a b = List.mem d (a @ b) = (List.mem d a || List.mem d b) [@@vox.check]
let join_among doors a b = among doors (a @ b) = (among doors a && among doors b) [@@vox.check]
let join_in_order (door : int) a b =
  not (in_order a && none_after door a && in_order b && all_after door b)
  || in_order (a @ door :: b)
[@@vox.check]

let sorted doors result = in_order result && among doors result

let rec sort doors =
  match doors with
  | [] -> []
  | door :: rest -> sort (up_to door rest) @ door :: sort (after door rest)
[@@vox.ensures sorted]

let nothing_lost d doors = List.mem d (sort doors) = List.mem d doors [@@vox.check]
