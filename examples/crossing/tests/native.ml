(* Run every light through all of its seconds, and compare with a table. *)
open Signal

let table = List.init 58 (fun i ->
  if i < 25 then { light = Green; left = 25 - i }
  else if i < 28 then { light = Amber; left = 28 - i }
  else { light = Red; left = 58 - i })

let () =
  let count = ref 0 in
  let after i = List.nth table ((i + 1) mod 58) in
  let check i before =
    assert (working before);
    assert (tick before = after i);
    List.iteri (fun j b -> assert (follows before b = (j = (i + 1) mod 58))) table;
    incr count in
  List.iteri check table;
  List.iter (fun left -> List.iter (fun light -> assert (not (working { light; left }))) [ Red; Green; Amber ])
    [ min_int; -1; 0; 31; max_int ];
  let lights = [ Red; Green; Amber ] in
  List.iter (fun a -> List.iter (fun b ->
    let at light = { light; left = 1 } in
    assert (safe (at a) (at b) = (a = Red || b = Red));
    assert (stopped [: at a; at b :] = (a = Red && b = Red))) lights) lights;
  Printf.printf "%d seconds passed\n" !count
