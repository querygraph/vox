(* A small language server. It reads the open files as they are in the editor, and the others from
   the disk. It never runs a user's program and never starts AnTT. *)
open Vox_translate
open Vox_build
module J = Yojson.Safe.Util

(* {1 Messages} *)

let read input =
  let rec headers length =
    match In_channel.input_line input with
    | None -> None
    | Some line ->
      match String.trim line with
      | "" -> length
      | line ->
        match String.index_opt line ':' with
        | Some i when String.lowercase_ascii (String.sub line 0 i) = "content-length" ->
          headers (int_of_string_opt (String.trim (Str.string_after line (i + 1))))
        | _ -> headers length in
  Option.bind (headers None) (In_channel.really_input_string input) |> Option.map Yojson.Safe.from_string

let write fields =
  let text = Yojson.Safe.to_string (`Assoc (("jsonrpc", `String "2.0") :: fields)) in
  Printf.printf "Content-Length: %d\r\n\r\n%s%!" (String.length text) text

(* {1 Documents} *)

type document = { uri : string; version : int; text : string }

type t = {
  origin : string;  (* The folder of the workspace. *)
  compiler : Compiler.t Lazy.t;
  runtime : unit -> Yojson.Safe.t * (string * string) list;
  documents : (string, document) Hashtbl.t;  (* By path. *)
}

let decode text =
  let digit = Str.regexp "%[0-9a-fA-F][0-9a-fA-F]" in
  Str.global_substitute digit
    (fun s -> String.make 1 (Char.chr (int_of_string ("0x" ^ String.sub (Str.matched_string s) 1 2)))) text

(* A file of the workspace that Vox can read. *)
let path_of t uri =
  let local = List.find_map (fun prefix -> if String.starts_with ~prefix uri then Some (Str.string_after uri (String.length prefix)) else None) in
  match local [ "file://localhost/"; "file:///" ] with
  | None -> None
  | Some rest ->
    let path = "/" ^ decode rest in
    if not (List.exists (Filename.check_suffix path) [ ".ml"; ".mli"; ".antt" ]) then None
    else
      match Unix.realpath (Filename.dirname path) with
      | exception Unix.Unix_error _ -> None
      | folder when folder = t.origin || String.starts_with ~prefix:(t.origin ^ "/") folder -> Some (Filename.concat folder (Filename.basename path))
      | _ -> None

let open_ t path = Hashtbl.find_opt t.documents path
let beside path extension = Filename.remove_extension path ^ extension

let publish t path found =
  let { uri; version; text } = Hashtbl.find t.documents path in
  let items = List.map (Diagnose.json text) (Option.to_list found) in
  write
    [ "method", `String "textDocument/publishDiagnostics";
      "params", `Assoc [ "uri", `String uri; "version", `Int version; "diagnostics", `List items ] ]

let problem path ~code ~category message =
  Diagnose.in_file (Filename.basename path) (Issue.make ~file:(Filename.basename path) ~code ~category Messages.start "%s" message)

(* A project that changed after its last build still links the old objects. *)
let stale plan (project : Project.t) overrides =
  match plan with
  | Some (plan : Manifest.t) when List.exists (fun (m : Project.t) -> m.file = project.file) plan.targets ->
    (match Builds.changed plan project (Project.sources ~overrides ~partial:true project) with
     | [] -> None
     | names -> Some (Printf.sprintf "Rebuild with vox build . after changes to %s." (String.concat ", " names)))
  | _ -> None

let look t (plan : Manifest.t option) path =
  let project =
    let listed (plan : Manifest.t) = List.find_opt (fun (m : Project.t) -> m.file = path) (plan.targets @ Manifest.modules plan) in
    Option.value (Option.bind plan listed) ~default:(Project.make path []) in
  let texts m =
    let one extension =
      let file = beside m.Project.file extension in
      Option.map (fun d -> Filename.basename file, d.text) (open_ t file) in
    List.filter_map one [ ".ml"; ".mli"; ".antt" ] in
  let overrides = List.concat_map texts (project :: Project.closure project) in
  let warning = stale plan project overrides in
  let warn message = Some (problem path ~code:"V304" ~category:"stale" message) in
  match Diagnose.diagnose ~overrides ~runtime:t.runtime ~cases:4096 ~mode:Read (Lazy.force t.compiler) project with
  | None -> Option.bind warning warn
  | Some { category = "manual"; _ } when warning <> None -> Option.bind warning warn
  | Some issue -> Some (Diagnose.in_file (Filename.basename path) issue)
  | exception (Failure message | Sys_error message) when warning = None -> Some (problem path ~code:"V301" ~category:"contract" message)
  | exception (Failure _ | Sys_error _) -> Option.bind warning warn
  | exception Vox_system.Process.Unavailable message -> Some (problem path ~code:"V501" ~category:"tool" message)
  | exception Vox_system.Process.Timeout -> Some (problem path ~code:"V401" ~category:"timeout" "a program took too long")

let check t plan path =
  let interface = beside path ".mli" in
  if open_ t path = None then begin if open_ t interface <> None then publish t interface None end
  else begin
    let found = look t plan path in
    (* Show a problem of another file there too, unless its own check will do that. *)
    let elsewhere =
      match found with
      | Some { dependency = Some issue; _ } ->
        let source = Filename.concat (Filename.dirname path) issue.file in
        if open_ t source <> None && (source = interface || open_ t (beside source ".ml") = None) then Some (source, issue) else None
      | _ -> None in
    if open_ t interface <> None && Option.map fst elsewhere <> Some interface then publish t interface None;
    Option.iter (fun (source, issue) -> publish t source (Some { Diagnose.issue; dependency = None })) elsewhere;
    publish t path found
  end

(* Check a module and each open one that uses it. *)
let check_all t unit =
  match Manifest.find (Filename.dirname unit) with
  | exception (Failure message | Sys_error message | Yojson.Json_error message) ->
    let show path _ =
      if Filename.dirname path = Filename.dirname unit && Filename.check_suffix path ".ml" then
        publish t path (Some (problem path ~code:"V301" ~category:"contract" (Manifest.file ^ " " ^ message))) in
    Hashtbl.iter show t.documents
  | plan ->
    check t plan unit;
    let uses (m : Project.t) = open_ t m.file <> None && List.exists (fun (l : Project.t) -> l.file = unit) (Project.closure m) in
    let targets = Option.fold ~none:[] ~some:(fun (p : Manifest.t) -> p.targets) plan in
    List.iter (fun (m : Project.t) -> check t plan m.file) (List.filter uses targets)

let update t action params =
  let document = J.member "textDocument" params in
  let uri = J.to_string (J.member "uri" document) in
  match path_of t uri with
  | None -> ()
  | Some path ->
    let version () = J.to_int (J.member "version" document) in
    let known = open_ t path in
    let changed =
      match action, known with
      | "didOpen", _ ->
        Hashtbl.replace t.documents path { uri; version = version (); text = J.to_string (J.member "text" document) };
        true
      | "didClose", Some _ -> publish t path None; Hashtbl.remove t.documents path; true
      | "didChange", Some d when version () > d.version ->
        let changes = J.to_list (J.member "contentChanges" params) in
        let text = J.to_string (J.member "text" (List.nth changes (List.length changes - 1))) in
        Hashtbl.replace t.documents path { uri; version = version (); text };
        true
      | "didSave", Some _ -> true
      | _ -> false in
    if changed then check_all t (beside path ".ml")

(* {1 The protocol} *)

let serve () =
  set_binary_mode_in stdin true;
  set_binary_mode_out stdout true;
  let compiler = lazy (Compiler.find ()) in
  let runtime = Vox_system.Tasks.once (fun () -> Checked.temporary (fun root -> Runtime.build (Lazy.force compiler) ~root)) in
  let t = { origin = Unix.realpath (Sys.getcwd ()); compiler; runtime; documents = Hashtbl.create 16 } in
  let capabilities : Yojson.Safe.t =
    `Assoc
      [ "positionEncoding", `String "utf-16";
        "textDocumentSync", `Assoc [ "openClose", `Bool true; "change", `Int 1; "save", `Bool true ] ] in
  let rec go ~closing =
    match read stdin with
    | None -> if closing then 0 else 1
    | Some message ->
      let id = J.member "id" message and params = J.member "params" message in
      match J.member "method" message with
      | `String "exit" -> if closing then 0 else 1
      | `String "initialize" ->
        write [ "id", id; "result", `Assoc [ "capabilities", capabilities; "serverInfo", `Assoc [ "name", `String "vox" ] ] ];
        go ~closing
      | `String "shutdown" -> write [ "id", id; "result", `Null ]; go ~closing:true
      | `String _ when id <> `Null ->
        write [ "id", id; "error", `Assoc [ "code", `Int (-32601); "message", `String "Unsupported request" ] ];
        go ~closing
      | `String name when not closing ->
        (match String.split_on_char '/' name with
         | [ "textDocument"; action ] -> update t action params
         | _ -> ());
        go ~closing
      | _ -> go ~closing in
  go ~closing:false
