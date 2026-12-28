(* How a command ends. 0 is a proof, 1 is a program that Vox refuses or cannot read, and 2 means
   that there is no answer. *)
open Vox_translate
open Vox_build
open Vox_report

type 'a t = Done of 'a | Problems of Issue.t list | Failed of { code : string; category : string; message : string }

(* No exception should get this far. *)
let mistake error = "Vox made a mistake, and has no answer. Please report this file with the text " ^ Printexc.to_string error

let run ~jobs f =
  let failed code category message = Failed { code; category; message } in
  match f () with
  | result -> Done result
  | exception Issue.Found issue -> Problems [ issue ]
  | exception Checked.Failed refused -> Problems (Locate.issues ~jobs refused)
  | exception Vox_system.Process.Timeout -> failed "V401" "timeout" "a program took too long"
  | exception Vox_system.Process.Unavailable message -> failed "V501" "tool" message
  | exception Laws.Nothing_to_prove file ->
    failed "V301" "contract" (Printf.sprintf "mark a Boolean property with [@@vox.check] or write a law in %s" file)
  | exception (Failure message | Sys_error message | Yojson.Json_error message) -> failed "V301" "contract" message
  | exception Unix.Unix_error (error, _, path) -> failed "V501" "tool" (Printf.sprintf "%s %s" (Unix.error_message error) path)
  | exception ((Invalid_argument _ | Not_found | Assert_failure _ | Match_failure _ | Division_by_zero) as error) ->
    failed "V501" "tool" (mistake error)

(* Go on only if this says something about the program. *)
let answered = function
  | Failed { code = "V401"; _ } -> raise Vox_system.Process.Timeout
  | Failed { code = "V501"; message; _ } -> Vox_system.Process.unavailable "%s" message
  | Failed { message; _ } -> failwith message
  | Problems ({ category = "tool" | "timeout"; _ } as issue :: _) -> raise (Issue.Found issue)
  | Problems _ | Done _ -> ()

let status = function
  | Done _ -> 0
  | Problems ({ category = "tool" | "timeout" | "resource"; _ } :: _) | Failed { category = "tool" | "timeout"; _ } -> 2
  | Problems _ | Failed _ -> 1

let json ~command to_json = function
  | Done result -> to_json result
  | Problems issues -> `Assoc [ "proof", `Bool false; "diagnostics", `List (List.map Json.issue issues) ]
  | Failed { code; category; message } ->
    `Assoc [ "proof", `Bool false; "command", `String command; "code", `String code; "category", `String category; "error", `String message ]

let issue_line (i : Issue.t) =
  Printf.sprintf "%s:%d:%d: %s %s" i.file i.span.first.line (i.span.first.column + 1) i.code i.message
