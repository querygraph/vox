(* What the developers of Vox run, from the top of the repository:

     dev guide                      check the Guide and write the manuscript of the book
     dev readers EPUB               check the reading editions
     dev site DOWNLOADS FOLDER      make the download page, with --preview before a release
     dev library FOLDER             make the archive of the Aurox library
     dev program PROGRAM OUT        copy a program for others, without this computer's folders
     dev image INPUTS ...           make the checker's image, see tools/portable/README.md
     dev words RATTLE               compare the names that Vox refuses with the words that AnTT keeps *)

let usage () = prerr_string "Usage: dev guide | readers EPUB | site DOWNLOADS FOLDER [--preview] | library FOLDER | program PROGRAM OUT\n       dev image fetch INPUTS RATTLE | image build INPUTS RATTLE BINARIES RUST_DOCS FOLDER\n       dev words RATTLE\n"; exit 2

let () =
  let run () = match List.tl (Array.to_list Sys.argv) with
    | [ "guide" ] -> Guide.prepare ()
    | [ "readers"; epub ] -> Readers.check_all epub
    | [ "site"; downloads; folder ] -> Site.build ~preview:false downloads folder
    | [ "site"; downloads; folder; "--preview" ] -> Site.build ~preview:true downloads folder
    | [ "library"; folder ] -> Library.write folder
    | [ "program"; program; out ] -> Program.write program out
    | [ "image"; "fetch"; inputs; rattle ] -> Image.fetch ~inputs ~rattle
    | [ "image"; "build"; inputs; rattle; binaries; rust; folder ] -> Image.build ~inputs ~rattle ~binaries ~rust folder
    | [ "words"; rattle ] -> Words.check (Image.shown rattle)
    | _ -> usage () in
  match run () with
  | () -> ()
  | exception (Failure m | Sys_error m | Vox_system.Process.Unavailable m) -> prerr_endline m; exit 1
