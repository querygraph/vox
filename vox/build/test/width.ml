(* Memory ends before a count of elements or the length of two strings together comes near [max_int]. That is so
   for integers of 63 bits, and the translator relies on it only for them. Compile two programs, say that integers
   have 31 bits, and see that it does not: width.exe COUNT.ml JOIN.ml *)
open Vox_build
open Vox_translate

(* The report as a compiler for a machine with 32-bit words would give it. *)
let rec narrow (json : Yojson.Safe.t) : Yojson.Safe.t =
  match json with
  | `Assoc fields ->
    let field = function
      | "intBits", _ -> "intBits", `Int 31
      | "arrayLimit", _ -> "arrayLimit", `Int 4194303
      | name, value -> name, narrow value in
    `Assoc (List.map field fields)
  | `List items -> `List (List.map narrow items)
  | other -> other

type answer = Proved | Refused of string

let translate file report =
  match Translate.translate ~cases:256 { file; report = Decode.report report; uses = []; offered = false; laws = [] } with
  | (_ : Translate.proof) -> Proved
  | exception Issue.Found i -> Refused (i.code ^ " " ^ i.message)

let () =
  let compiler = Compiler.find () in
  let wrong = ref 0 in
  let show = function Proved -> "a proof" | Refused text -> text in
  let expect what fine answer = if not (fine answer) then begin incr wrong; Printf.printf "%s: %s\n" what (show answer) end in
  let both path fine =
    let project = Project.make path [] in
    let file = Project.name project in
    let report, _ = Checked.compile compiler project (Project.sources project) in
    expect (file ^ " with 63 bits") (( = ) Proved) (translate file report);
    expect (file ^ " with 31 bits") fine (translate file (narrow report)) in
  (* A sum of counts is an addition like any other there, and nothing says that it fits. *)
  let unknown = "V302 length needs a proof of a result within min_int and max_int." in
  both Sys.argv.(1) (function Refused text -> String.starts_with ~prefix:unknown text | Proved -> false);
  both Sys.argv.(2) (( = ) (Refused "V201 join strings only where integers have 63 bits"));
  Printf.printf "2 programs for 63 and for 31 bits, %d wrong\n" !wrong;
  if !wrong > 0 then exit 1
