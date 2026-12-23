open Setlist

let songs =
  [ { title = "Opening"; seconds = 1500 }; { title = "The long one"; seconds = 2400 };
    { title = "Slow dance"; seconds = 1800 }; { title = "Encore"; seconds = 300 } ]

let () = List.iter (fun song -> print_endline song.title) (show songs)
