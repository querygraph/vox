(* Try every short rota, and the days around zero and at the limits. *)
open Rota

let person hours = { name = "Ines"; hours }

let () =
  let people = List.map person [ min_int; 0; 8; max_int ] in
  let rotas = [] :: List.concat_map (fun a -> [ a ] :: List.map (fun b -> [ a; b ]) people) people in
  let check rota =
    assert (staffed rota = (rota <> []));
    assert (hours rota = match rota with [] -> 0 | p :: _ -> p.hours) in
  List.iter check rotas;
  let days = [ min_int; -1; max_int ] @ List.init 1000 Fun.id in
  let week = [| 8; 8; 8; 8; 8; 6; 4 |] in
  List.iter (fun day -> assert (shift day = if day < 0 then 0 else week.(day mod 7))) days;
  Printf.printf "%d rotas and %d days\n" (List.length rotas) (List.length days)
