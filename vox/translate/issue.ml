(* A problem to show at a place in a source file. Columns count bytes. *)
type position = { line : int; column : int }
type span = { first : position; last : position }

(* One line of a native program that repeats a problem which Vox found in its model. *)
type observation = {
  prints : string;  (* An OxCaml string, computed from the compiled functions and the inputs [x0], [x1] and so on. *)
  expected : string;  (* What it is if the model is right. *)
  note : string;  (* What to tell the author then. *)
}

type replay = {
  inputs : string list;  (* As OxCaml expressions. *)
  elements : Z.t;  (* About how many array elements it needs. *)
  observations : unit -> observation list;
}

type t = { file : string; span : span; code : string; category : string; message : string; replay : replay option }

exception Found of t

let make ?replay ~file ~code ~category span format =
  Printf.ksprintf (fun message -> { file; span; code; category; message; replay }) format

let raise_ ?replay ~file ~code ~category span format =
  Printf.ksprintf (fun message -> raise (Found { file; span; code; category; message; replay })) format

let unsupported ~file span = raise_ ~file ~code:"V201" ~category:"unsupported" span
let contract ~file span = raise_ ~file ~code:"V301" ~category:"contract" span
let resource ~file span = raise_ ~file ~code:"V402" ~category:"resource" span
