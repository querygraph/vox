open Directory

let book =
  Iarray.of_list
    [ { number = 2010; name = "Ada" }; { number = 2042; name = "Grace" };
      { number = 3001; name = "Edsger" }; { number = 4004; name = "Barbara" } ]

let () = List.iter (fun number -> print_endline (caller book number)) [ 3001; 2010; 2500 ]
