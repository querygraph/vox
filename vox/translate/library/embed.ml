(* Write files as an OCaml module, so that Vox is one program. With --names, each keeps its
   extension in its name. *)
let () =
  let whole, files =
    match List.tl (Array.to_list Sys.argv) with "--names" :: files -> true, files | files -> false, files in
  print_string "let files = [\n";
  let add path =
    let text = In_channel.with_open_bin path In_channel.input_all in
    let name = Filename.basename path in
    Printf.printf "  %S, {vox|%s|vox};\n" (if whole then name else Filename.remove_extension name) text in
  List.iter add files;
  print_string "]\n\nlet file name = List.assoc name files\n"
