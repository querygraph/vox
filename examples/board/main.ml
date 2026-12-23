open Board

let size = { width = 3; height = 2 }
let cells = "vox..!"

let () =
  List.iter
    (fun (x, y) -> Printf.printf "(%d, %d) holds %c\n" x y (cell_or size cells ~x ~y ~outside:'?'))
    [ 2, 0; 2, 1; 3, 0 ]
