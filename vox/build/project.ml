type t = { file : string; uses : t list; offered : bool; only : string option }

let name t = Filename.basename t.file
let unit_name t = Compiler.unit_name t.file

let closure t =
  let rec add found library =
    if List.exists (fun l -> l.file = library.file) found then found
    else List.fold_left add found library.uses @ [ library ] in
  List.fold_left add [] t.uses

let make ?only ?(offered = false) file uses =
  let t = { file; uses; offered; only } in
  if only = Some "" then failwith "provide a top-level function name after --only";
  let units = List.map (fun m -> String.lowercase_ascii (unit_name m)) (closure t @ [ t ]) in
  if List.length (List.sort_uniq compare units) <> List.length units then
    failwith "choose distinct compilation units for the provider and caller";
  t

type sources = (string * string) list

let simple = Str.regexp "^[a-zA-Z][a-zA-Z0-9_]*\\.ml$"

let with_extension file extension = Filename.remove_extension file ^ extension
let is_link path = match Unix.lstat path with { st_kind = S_LNK; _ } -> true | _ -> false | exception Unix.Unix_error _ -> false

let read ~overrides ~partial file =
  if not (Str.string_match simple (Filename.basename file) 0) then
    failwith "expected a simple OxCaml filename, for example shapes.ml";
  let one extension =
    let path = with_extension file extension in
    let name = Filename.basename path in
    match List.assoc_opt name overrides with
    | Some text -> Some (name, text)
    | None ->
      if (extension = ".ml" && not partial) || is_link path || Sys.file_exists path then Some (name, Compiler.read_file path)
      else None in
  List.filter_map one [ ".ml"; ".mli"; ".antt" ]

let sources ?(overrides = []) ?(partial = false) t =
  let library l =
    let files = read ~overrides ~partial l.file in
    if (not partial) && not (List.mem_assoc (name l ^ "i") files) then
      failwith (name l ^ " needs an explicit .mli before another module can use it");
    files in
  let own = read ~overrides ~partial t.file in
  own @ List.concat_map library (closure t)

let check_paths t =
  let check m extension =
    let path = with_extension m.file extension in
    let regular = match Unix.lstat path with { st_kind = S_REG; _ } -> true | _ -> false | exception Unix.Unix_error (ENOENT, _, _) -> true in
    if not regular then failwith ("expected a regular file for " ^ Filename.basename path) in
  List.iter (fun m -> List.iter (check m) [ ".ml"; ".mli"; ".antt" ]) (closure t @ [ t ])
