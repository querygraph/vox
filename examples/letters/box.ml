type letter = { unread : bool; pages : int }

let rec size box =
  match box with
  | [] -> 0
  | _ :: rest -> 1 + size rest

let rec unread box =
  match box with
  | [] -> 0
  | letter :: rest -> (if letter.unread then 1 else 0) + unread rest

let rec read_all box =
  match box with
  | [] -> []
  | letter :: rest -> { letter with unread = false } :: read_all rest

let at_most_all box = unread box <= size box [@@vox.check]
let nothing_lost box = size (read_all box) = size box [@@vox.check]
let nothing_left box = unread (read_all box) = 0 [@@vox.check]

let zero_means_none box =
  (unread box = 0) = not (List.exists (fun letter -> letter.unread) box)
[@@vox.check]
