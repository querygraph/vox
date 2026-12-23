(* Compare the badges of every combination of a name, a company and a number of visits with a
   direct answer. *)
open Badges

let () =
  let count = ref 0 in
  let names = [ ""; "A"; "Ada"; "\000"; String.make 300 'x' ] in
  let guest name company visits =
    let title = List.find (( <> ) "") [ name; Option.value company ~default:""; "Guest" ] in
    let stars = if visits < 0 then 0 else if visits > 3 then 3 else visits in
    assert (badge { name; company; visits } = { title; initial = title.[0]; stars });
    incr count in
  let companies = None :: List.map Option.some names in
  List.iter (fun name -> List.iter (fun company ->
    List.iter (guest name company) [ min_int; -1; 0; 1; 3; 4; max_int ]) companies) names;
  Printf.printf "%d badges agree\n" !count
