open Oven

let () =
  let door = Door.push Door.Open in
  if ready door (Heat.set 220) then print_endline "Put it in";
  Printf.printf "%d minutes\n" (bake 220)
