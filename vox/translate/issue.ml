(* A problem to show at a place in a source file. Columns count bytes. *)
type position = { line : int; column : int }
type span = { first : position; last : position }

type t = { file : string; span : span; code : string; category : string; message : string }

exception Found of t

let raise_ ~file ~code ~category span format =
  Printf.ksprintf (fun message -> raise (Found { file; span; code; category; message })) format

let unsupported ~file span = raise_ ~file ~code:"V201" ~category:"unsupported" span
let contract ~file span = raise_ ~file ~code:"V301" ~category:"contract" span
let resource ~file span = raise_ ~file ~code:"V402" ~category:"resource" span
