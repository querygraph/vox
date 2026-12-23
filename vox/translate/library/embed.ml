(* Write the AnTT library files as an OCaml module, so that Vox is one program. *)
let () =
  print_string "let files = [\n";
  let add path =
    let text = In_channel.with_open_bin path In_channel.input_all in
    Printf.printf "  %S, {antt|%s|antt};\n" Filename.(remove_extension (basename path)) text in
  List.iter add (List.tl (Array.to_list Sys.argv));
  print_string "]\n\nlet file name = List.assoc name files\n"
