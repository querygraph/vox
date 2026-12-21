let display flags i =
  match Probe.sample [: -7; 18; 35 :] flags i with
  | Some x -> Printf.printf "level %d\n" x
  | None -> print_endline "unavailable"

let () =
  display [: true; true :] 0;
  display [: true; true :] 1;
  display [: true; false :] 1;
  display [: true :] 2
