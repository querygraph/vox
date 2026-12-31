(* The program as others get it: without the folders of the computer that built it.

   They get in by two ways. The linker notes where each object file was, and stripping drops those notes. The compiler's
   own library, which Vox links to read types, has the folder that the compiler was installed in. Vox never uses that one,
   because it asks the user's compiler. Another text of the same length takes its place, so nothing moves in the file. *)

let neutral prefix =
  let name = "/built-elsewhere" in
  if String.length prefix < String.length name then Printf.ksprintf failwith "the switch's folder %s is too short to hide" prefix;
  name ^ String.make (String.length prefix - String.length name) '-'

let has text part = match Str.search_forward (Str.regexp_string part) text 0 with _ -> true | exception Not_found -> false

let write program out =
  let run command = ignore (Image.output command) in
  let library = String.trim (Image.output [ "ocamlopt.opt"; "-config-var"; "standard_library" ]) in
  let prefix = Filename.dirname (Filename.dirname library) in
  let bytes = Str.global_replace (Str.regexp_string prefix) (neutral prefix) (Vox_build.Compiler.read_file program) in
  Vox_build.Files.write (Filename.dirname out) (Filename.basename out, bytes);
  run [ "strip"; "-S"; out ];
  (* A Mac with Apple silicon only starts a program whose signature fits its bytes. *)
  if Image.output [ "uname" ] = "Darwin\n" then run [ "codesign"; "--force"; "--sign"; "-"; out ];
  Unix.chmod out 0o755;
  let text = Vox_build.Compiler.read_file out in
  let left = List.filter (has text) [ prefix; Sys.getcwd (); Sys.getenv "HOME" ] in
  if left <> [] then begin Sys.remove out; Printf.ksprintf failwith "%s names %s" program (String.concat " and " left) end;
  Printf.printf "%s  %s\n" (Vox_system.Sha256.string text) out
