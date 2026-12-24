type mail = { sent : bool; urgent : bool }

(* Easy to read, but each mail needs room on the stack until the last one is done. *)
let rec waiting mails =
  match mails with
  | [] -> []
  | mail :: rest -> if mail.sent then waiting rest else mail :: waiting rest

(* This one doesn't need the stack. It finds the last mail first, so it turns the list around. *)
let queue mails =
  let rec go found mails =
    match mails with
    | [] -> List.rev found
    | mail :: rest -> go (if mail.sent then found else mail :: found) rest in
  go [] mails

let same mails = queue mails = waiting mails [@@vox.check]
let in_parts first second = queue (first @ second) = queue first @ queue second [@@vox.check]

let backward (mails : mail list) = List.fold_left (fun found mail -> mail :: found) [] mails
let there_and_back mails = backward (backward mails) = mails [@@vox.check]
