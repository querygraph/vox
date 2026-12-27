(* The Aurox library as an archive of its own. The tar inside is the same on every computer.
   Around it, the gzip of macOS and the one of Linux write different bytes. *)

open Vox_system
open Vox_kernels

let write folder =
  let read = Vox_build.Compiler.read_file in
  let files = List.filter (( <> ) "") (String.split_on_char '\n' (Image.output [ "git"; "ls-files"; "aurox" ])) in
  if files = [] then failwith "git knows no files of aurox here";
  let name = "aurox-" ^ Site.version () in
  (* The scheduler is a link into LeanOx, and the archive gets the file. *)
  let entry path = name ^ "/" ^ Filename.basename path, Tar.File (read path) in
  let license = name ^ "/LICENSE", Tar.File (read "LICENSE") in
  let bytes = Image.compressed (Image.archive (license :: List.map entry files)) in
  Vox_build.Files.write folder (name ^ ".tar.gz", bytes);
  Printf.printf "%s  %s.tar.gz\n" (Sha256.string bytes) name
