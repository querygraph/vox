type comment = { likes : int; replies : comment list }

let most = 100

let fits (_ : comment) n = 1 <= n && n <= most

(* The comment and all replies to it, however deep. It stops at [most]. *)
let rec count comment =
  List.fold_left (fun n reply -> min most (n + count reply)) 1 comment.replies
[@@vox.ensures fits]

(* Like one comment, unless its counter is full. *)
let like comment =
  if comment.likes < max_int then { comment with likes = comment.likes + 1 } else comment
