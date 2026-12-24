type folder = Inbox | Archive | Trash
type mail = { unread : bool; starred : bool; folder : folder }

(* A phone shows the new mail with the last one first, and says where each one is. *)
let fresh mail = mail.unread && mail.folder <> Trash
let screen mails = List.rev (List.map (fun mail -> mail.folder) (List.filter fresh mails))
let badge mails = List.exists fresh mails

(* A server may turn the list around first. *)
let either_way mails =
  screen mails = List.map (fun mail -> mail.folder) (List.filter fresh (List.rev mails))
[@@vox.check]

(* It may also send the mail in two parts. The later one goes on top. *)
let in_parts first second = screen (first @ second) = screen second @ screen first
[@@vox.check]

let same_badge first second = badge (first @ second) = (badge first || badge second)
[@@vox.check]
