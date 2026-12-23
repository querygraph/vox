(* A wrong answer that the program really gives, at the place in its source that causes it. *)
open Vox_translate

let at ~file ~code span format = Issue.make ~file ~code ~category:"counterexample" span format
let place event = Decode.span (Yojson.Safe.Util.member "span" event)
let show (p : Issue.t) = Printf.sprintf "%s:%d:%d: %s %s" p.file p.span.first.line (p.span.first.column + 1) p.code p.message
