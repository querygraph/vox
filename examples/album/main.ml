open Album

let rec show = function
  | Tile name -> name
  | Spread (l, r) -> "(" ^ show l ^ ", " ^ show r ^ ")"

let () =
  let album =
    Spread (Tile (Some "oak"), Spread (Tile None, Tile (Some "pine"))) in
  let with_photos = fill "sky" album in
  Printf.printf "complete %b -> %b\n" (complete album) (complete with_photos);
  print_endline (show (render "unused" with_photos))
