(* Folders that other Vox processes read at the same time. *)
open Vox_system

let is_link path = match Unix.lstat path with { st_kind = S_LNK; _ } -> true | _ -> false | exception Unix.Unix_error _ -> false

let rec make_folder path =
  if not (Sys.file_exists path) then begin
    make_folder (Filename.dirname path);
    try Unix.mkdir path 0o755 with Unix.Unix_error (EEXIST, _, _) -> ()
  end

(* Every regular file below a folder, by its path from there. *)
let rec tree ?(from = "") folder =
  let one name =
    let path = Filename.concat folder name and shown = if from = "" then name else from ^ "/" ^ name in
    match (Unix.lstat path).st_kind with
    | S_REG -> [ shown, Compiler.read_file path ]
    | S_DIR -> tree ~from:shown path
    | _ -> failwith ("expected only regular files in " ^ folder) in
  List.concat_map one (List.sort compare (Array.to_list (Sys.readdir folder)))

let write folder (name, bytes) =
  let path = Filename.concat folder name in
  make_folder (Filename.dirname path);
  Compiler.write_file path bytes

(* Write a folder next to its place and move it there whole. Another process may have done the
   same first, and then its result stays. So does a file of that name. *)
let publish_folder folder files =
  let parent = Filename.dirname folder in
  make_folder parent;
  let stage = Filename.temp_dir ~temp_dir:parent ".vox-" "" in
  List.iter (write stage) files;
  Unix.chmod stage 0o755;
  let discard () = ignore (Process.run [ "rm"; "-r"; stage ]) in
  match Unix.rename stage folder with
  | () -> true
  | exception Unix.Unix_error ((EEXIST | ENOTEMPTY | ENOTDIR), _, _) -> discard (); false
  | exception error -> discard (); raise error

let publish path bytes =
  let stage = Filename.temp_file ~temp_dir:(Filename.dirname path) ".vox-" "" in
  Compiler.write_file stage bytes;
  Unix.chmod stage 0o644;
  Unix.rename stage path
