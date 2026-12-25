(* The house numbers up to this one, and those after it. *)
let up_to (door : int) doors = List.filter (fun d -> d <= door) doors
let after (door : int) doors = List.filter (fun d -> d > door) doors

let rec sort doors =
  match doors with
  | [] -> []
  | door :: rest -> sort (up_to door rest) @ door :: sort (after door rest)

(* Nothing is lost. *)
let up_to_has (door : int) d doors =
  List.mem d (up_to door doors) = (d <= door && List.mem d doors) [@@vox.check]
let after_has (door : int) d doors =
  List.mem d (after door doors) = (d > door && List.mem d doors) [@@vox.check]
let nothing_lost d doors = List.mem d (sort doors) = List.mem d doors [@@vox.check]

(* The numbers are in order. *)
let rec in_order (doors : int list) =
  match doors with
  | first :: (next :: _ as rest) -> first <= next && in_order rest
  | _ -> true

let none_after (door : int) doors = List.for_all (fun d -> d <= door) doors
let all_after (door : int) doors = List.for_all (fun d -> d > door) doors

let join_in_order (door : int) a b =
  not (in_order a && none_after door a && in_order b && all_after door b)
  || in_order (a @ door :: b)
[@@vox.check]

let sort_ends (door : int) doors =
  not (none_after door doors) || none_after door (sort doors) [@@vox.check]
let sort_starts (door : int) doors =
  not (all_after door doors) || all_after door (sort doors) [@@vox.check]

let sort_in_order doors = in_order (sort doors) [@@vox.check]
