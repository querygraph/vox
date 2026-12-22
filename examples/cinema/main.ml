let show frame last =
  match Player.next frame last with
  | None -> print_endline "no frame"
  | Some n -> Timeline.display n

let () =
  show 4 8;
  show 8 8;
  show 9 8;
  show max_int max_int
