open Boxes

let name = function Large -> "large" | Medium -> "medium" | Small -> "small"

let () = print_endline (String.concat " " (List.map name (stack [ Small; Large; Medium; Large ])))
