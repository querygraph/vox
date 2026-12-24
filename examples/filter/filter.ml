type mail = { unread : bool; starred : bool }

type filter =
  | Unread
  | Starred
  | Not of filter
  | Both of filter * filter

let rec matches mail = function
  | Unread -> mail.unread
  | Starred -> mail.starred
  | Not f -> not (matches mail f)
  | Both (f, g) -> matches mail f && matches mail g

(* The same filter as steps for a small machine with a stack. *)
type step = Load_unread | Load_starred | Flip | Join

let rec compile = function
  | Unread -> [ Load_unread ]
  | Starred -> [ Load_starred ]
  | Not f -> compile f @ [ Flip ]
  | Both (f, g) -> compile f @ compile g @ [ Join ]

let next mail step stack =
  match step, stack with
  | Load_unread, _ -> mail.unread :: stack
  | Load_starred, _ -> mail.starred :: stack
  | Flip, a :: rest -> not a :: rest
  | Join, a :: b :: rest -> (a && b) :: rest
  | (Flip | Join), _ -> stack

let rec run mail steps stack =
  match steps with
  | [] -> stack
  | step :: rest -> run mail rest (next mail step stack)

(* Two programs, one after the other. *)
let in_turn mail first second stack =
  run mail (first @ second) stack = run mail second (run mail first stack)
[@@vox.check]

let correct mail filter stack =
  run mail (compile filter) stack = matches mail filter :: stack
[@@vox.check]
