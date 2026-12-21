let () =
  let open Parcel in
  let letters = [East ("Ada", false); West (true, "Grace"); Empty] in
  let sealed = batch letters in
  assert (complete sealed);
  let names = List.map (pick "return") sealed in
  print_endline (String.concat ", " names);
  match priority (Some "Ada", Some "Grace") with
  | Some name -> Printf.printf "Deliver first to %s\n" name
  | None -> assert false
