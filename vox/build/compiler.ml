(* The native compiler of the OxCaml switch, and the interfaces that a compiled unit imports. *)
open Vox_system
module J = Yojson.Safe.Util

let version = "5.4.0+ox"

type t = { path : string; digest : string; standard_library : string; int_size : int; assembler : string; config : string }

let read_file path = In_channel.with_open_bin path In_channel.input_all
let write_file path text = Out_channel.with_open_bin path (fun out -> output_string out text)

(* Nothing in the user's environment may add flags. *)
let environment () = List.remove_assoc "OCAMLPARAM" (Process.environment ())

let output command =
  match Process.run ~environment:(environment ()) command with
  | { status = Exited 0; out; _ } -> out
  | { err; _ } -> Process.unavailable "%s" (if err = "" then "cannot run " ^ List.hd command else err)

(* The compiler is large, and its digest never leaves this machine, so use the faster hash. *)
let digest_of path = Digest.BLAKE256.(to_hex (file path))
let unchanged t = if digest_of t.path <> t.digest then Process.unavailable "changed compiler"

let field config name =
  let prefix = name ^ ": " in
  match List.find_opt (String.starts_with ~prefix) (String.split_on_char '\n' config) with
  | Some line -> Str.string_after line (String.length prefix)
  | None -> Process.unavailable "the compiler doesn't say its %s" name

(* The compiler on PATH, or the one of an opam switch if that is another version or the user names
   the switch. *)
let choose () =
  let with_config path = let path = Unix.realpath path in path, output [ path; "-config" ] in
  let on_path = lazy (Option.map with_config (Process.find "ocamlopt.opt")) in
  let named = match Sys.getenv_opt "VOX_SWITCH" with Some "" | None -> None | found -> found in
  match named, Lazy.force on_path with
  | None, Some (path, config) when field config "version" = version -> path, config
  | _ ->
    let switch = Option.value named ~default:version in
    let in_switch =
      match Process.run [ "opam"; "var"; "--switch"; switch; "bin" ] with
      | { status = Exited 0; out; _ } -> Process.find (Filename.concat (String.trim out) "ocamlopt.opt")
      | _ | exception Process.Unavailable _ -> None in
    match in_switch, Lazy.force on_path with
    | Some path, _ -> with_config path
    | None, Some found when named = None -> found
    | None, _ -> Process.unavailable "expected ocamlopt.opt from the %s switch" switch

let find () =
  let path, config = choose () in
  let found = field config "version" in
  if found <> version then Process.unavailable "expected OxCaml %s, got %s" version found;
  { path; digest = digest_of path; standard_library = field config "standard_library"; int_size = int_of_string (field config "int_size");
    assembler = field config "asm"; config }

(* Everything outside the project that a compiled module can depend on. *)
let identity t =
  let assembler = Process.find (List.hd (String.split_on_char ' ' t.assembler)) in
  let interface name = Filename.check_suffix name ".cmi" || Filename.check_suffix name ".cmx" in
  let library = List.filter interface (List.sort compare (Array.to_list (Sys.readdir t.standard_library))) in
  let files = Option.to_list assembler @ List.map (Filename.concat t.standard_library) library in
  Digest.BLAKE256.(to_hex (string (String.concat "\n" (t.config :: t.digest :: List.map digest_of files))))

(* The name of the unit in a file. *)
let unit_name file = String.capitalize_ascii (Filename.remove_extension (Filename.basename file))

let get name json = J.member name json
let set fields = function
  | `Assoc known -> `Assoc (List.filter (fun (name, _) -> not (List.mem_assoc name fields)) known @ fields)
  | _ -> invalid_arg "Compiler.set"

(* Find each interface that the unit imports, and check that it is the one the compiler used. The
   result has a digest of each file, since the compiler's own digest leaves out some of it. *)
let interfaces report ~search ~known =
  let find (name, digest) =
    let file = String.uncapitalize_ascii name ^ ".cmi" in
    let candidates = List.filter Sys.file_exists (List.map (fun folder -> Filename.concat folder file) search) in
    let path =
      match List.assoc_opt name known, candidates with
      | Some path, _ | None, path :: _ -> path
      | None, [] ->
        failwith (Printf.sprintf "missing imported interface %s in %s" name (J.to_string (get "unit" report))) in
    if (Vox_reader.Reading.interface_id path :> Yojson.Safe.t) <> `List [ `String name; digest ] then
      failwith ("imported interface mismatch in " ^ J.to_string (get "unit" report));
    name, `String (Sha256.file path) in
  `Assoc (List.map find (J.to_assoc (get "imports" report)))
