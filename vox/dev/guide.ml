(* Put the Guide and the design notes into one book, and check that the book says what the
   sources say: every listing is a file of the repository, and every link leads somewhere. *)
open Vox_system

let sources = [ "GUIDE.md"; "VERIFIED_OXCAML.md" ]
let out = "docs/book/build/vox.md"
let screens = "docs/book/screens"
let read = Vox_build.Compiler.read_file
let refuse format = Printf.ksprintf failwith format

let matches pattern text =
  let form = Str.regexp pattern in
  let rec from at = match Str.search_forward form text at with
    | exception Not_found -> []
    | start -> let stop = Str.match_end () in (start, stop) :: from (max stop (start + 1)) in
  from 0

let count piece text = List.length (matches (Str.quote piece) text)

(* The name that GitHub and Pandoc give a heading: letters, digits, _ and - of the lower-case
   text, with a hyphen for each space. Latin and Greek letters stay, but not signs like · and ’. *)
let anchor heading =
  let text = String.lowercase_ascii heading in
  let name = Buffer.create (String.length text) in
  let rec from at =
    if at < String.length text then begin
      let char = String.get_utf_8_uchar text at in
      let size = Uchar.utf_decode_length char in
      let kept = match text.[at] with
        | 'a' .. 'z' | '0' .. '9' | '_' | '-' -> true
        | _ -> let code = Uchar.to_int (Uchar.utf_decode_uchar char) in code >= 0xc0 && code < 0x2000 in
      if text.[at] = ' ' then Buffer.add_char name '-'
      else if kept then Buffer.add_string name (String.sub text at size);
      from (at + size)
    end in
  from 0;
  Buffer.contents name

let headings text =
  let heading line =
    let rec level i = if i < String.length line && line.[i] = '#' then level (i + 1) else i in
    match level 0 with
    | 0 -> None
    | n when n < String.length line && line.[n] = ' ' -> Some (String.sub line (n + 1) (String.length line - n - 1))
    | _ -> None in
  List.filter_map heading (String.split_on_char '\n' text)

(* Listings *)

let language path = match Filename.extension path with ".antt" -> "antt" | ".json" -> "json" | _ -> "ocaml"

let listing guide path parts =
  let next at part =
    let block = Printf.sprintf "```%s\n%s```" (language path) part in
    match matches (Str.quote block) guide with
    | [ (start, stop) ] when start >= at -> stop
    | found -> refuse "%s must be in GUIDE.md once, and its parts in order. Found %d times." path (List.length found) in
  ignore (List.fold_left next 0 parts)

(* Most chapters show a file at once. These add to it, each time with a part that starts here. *)
let additions = function
  | "examples/window/window.ml" -> [ "let together " ]
  | "examples/summary/summary.ml" -> [ "(* A sensor that is off "; "(* An alarm stays on"; "(* Did the range move " ]
  | _ -> []

let parts path text =
  let cut start text =
    let at = Str.search_forward (Str.regexp_string ("\n" ^ start)) text 0 in
    String.sub text 0 at, String.sub text (at + 1) (String.length text - at - 1) in
  let rec go text = function
    | [] -> [ text ]
    | start :: rest -> let part, text = cut start text in part :: go text rest in
  go text (additions path)

let files_in folder = Sys.readdir folder |> Array.to_list |> List.sort compare |> List.map (Filename.concat folder)

let files folder =
  let shown path = let name = Filename.basename path in
    List.mem (Filename.extension name) [ ".ml"; ".mli"; ".antt" ] || name = "vox.project.json" in
  List.filter shown (files_in folder)

(* These examples are not a chapter, or only a part of one. *)
let apart = [ "typesec"; "verified_access"; "verified_scheduler"; "vox" ]

let projects () =
  let folder name = Filename.concat "examples" name in
  (* The capitalized ones are Lean's. *)
  let is_project name = Char.lowercase_ascii name.[0] = name.[0] && (not (List.mem name apart)) && Sys.is_directory (folder name) in
  Sys.readdir "examples" |> Array.to_list |> List.filter is_project |> List.sort compare |> List.map folder

let listings guide =
  let single = [ "editors/vscode/example/volume.ml"; "editors/vscode/example/privacy.ml" ]
               @ List.map (Printf.sprintf "examples/vox/%s.ml") [ "squares"; "errors"; "bins"; "prefix" ] in
  let all = single @ List.concat_map files ("examples/circuit/automatic" :: projects ()) in
  List.iter (fun path -> listing guide path (parts path (read path))) all;
  List.length all

(* Links *)

let commit () =
  match Process.run [ "git"; "rev-parse"; "HEAD" ] with
  | { status = Exited 0; out; _ } -> String.trim out
  | { err; _ } -> failwith err

let link revision source target =
  if String.starts_with ~prefix:"https://" target then target
  else
    let name, fragment = match String.index_opt target '#' with
      | Some i -> String.sub target 0 i, String.sub target (i + 1) (String.length target - i - 1)
      | None -> target, "" in
    let path = if name = "" then source else if String.ends_with ~suffix:"/" name then String.sub name 0 (String.length name - 1) else name in
    if (not (Filename.is_relative path)) || List.mem ".." (String.split_on_char '/' path) || not (Sys.file_exists path) then
      refuse "%s refers to a missing source path %s" source target;
    (* Both are one book, so a link from one to the other stays inside it. *)
    let first () =
      let mark = if path = "GUIDE.md" then "## " else "# " in
      let line = List.find (String.starts_with ~prefix:mark) (String.split_on_char '\n' (read path)) in
      anchor (List.hd (headings line)) in
    let fragment = if fragment = "" && List.mem path sources then first () else fragment in
    let is_line = Str.string_match (Str.regexp "^L[0-9]+$") fragment 0 in
    if is_line then begin
      let line = int_of_string (String.sub fragment 1 (String.length fragment - 1)) in
      if line < 1 || line > List.length (String.split_on_char '\n' (read path)) then refuse "Missing line %s" target
    end
    else if fragment <> "" && not (List.exists (fun h -> anchor h = fragment) (headings (read path))) then
      refuse "Missing heading %s#%s" path fragment;
    if fragment <> "" && (not is_line) && List.mem path sources then "#" ^ fragment
    else
      let kind = if Sys.is_directory path then "tree" else "blob" in
      Printf.sprintf "https://github.com/querygraph/vox/%s/%s/%s%s" kind revision path (if fragment = "" then "" else "#" ^ fragment)

let screenshot = Str.regexp ("^ *!\\[\\([^]\n]+\\)\\](\\(" ^ screens ^ "/[a-z0-9-]+\\.png\\))$")

let chapter revision source =
  let text = read source in
  let body =
    if source <> "GUIDE.md" then text
    else
      (* The publisher supplies the title and imprint. *)
      let title = "# The Vox Guide\n" in
      if not (String.starts_with ~prefix:title text) then failwith "Check the book title and metadata";
      String.sub text (String.length title) (String.length text - String.length title) in
  let one (code, lines) line =
    if String.starts_with ~prefix:"```" line then not code, line :: lines
    else if code then code, line :: lines
    else if String.starts_with ~prefix:"![" (String.trim line) then
      if Str.string_match screenshot line 0 && Sys.file_exists (Str.matched_group 2 line) then code, line :: lines
      else refuse "Expected a caption and a local screenshot in %s" line
    else
      let line = if String.starts_with ~prefix:"##" line then String.sub line 1 (String.length line - 1) else line in
      let one whole =
        let target = Str.matched_group 1 whole in
        "](" ^ link revision source target ^ ")" in
      code, Str.global_substitute (Str.regexp "\\](\\([^)]+\\))") one line :: lines in
  let code, lines = List.fold_left one (false, []) (String.split_on_char '\n' body) in
  if code then refuse "Unclosed code block in %s" source;
  String.trim (String.concat "\n" (List.rev lines))

(* A reader has vox on the PATH. *)
let commands () =
  let one file =
    if matches "\\(^\\|[ \t`]\\)\\(aurox/\\|\\./\\)vox\\([ \t`]\\|$\\)" (read file) <> [] then
      refuse "%s should put the command on PATH and invoke vox directly" file in
  List.iter one [ "README.md"; "GUIDE.md"; "VERIFIED_OXCAML.md"; "vox/README.md"; "aurox/README.md"; "examples/typesec/README.md" ]

(* Only a project has the arguments for the compiler in a file. *)
let links file =
  let wrong = "vox build [^ \n]*\\.ml) &&\n[^`]*link\\.args0" in
  if List.exists (fun block -> matches wrong block <> []) (Str.split (Str.regexp "```") (read file)) then
    refuse "%s should link one checked file by its name, because it has no link.args0" file

let prepare () =
  commands ();
  let readme name = Printf.sprintf "examples/%s/README.md" name in
  List.iter links ("GUIDE.md" :: List.filter Sys.file_exists (List.map readme (Array.to_list (Sys.readdir "examples"))));
  let shown = listings (read "GUIDE.md") in
  let revision = commit () in
  Vox_build.Files.write "." (out, String.concat "\n\n" (List.map (chapter revision) sources) ^ "\n");
  Printf.printf "%s has %d listed files and only links that work.\n" out shown
