(* Whatever the timing, the results come in order and the earliest failure is the one reported. *)
open Vox_system

exception Piece of int

let () =
  let random = Random.State.make [| 1 |] in
  for round = 1 to 200 do
    let count = 1 + Random.State.int random 8 in
    let piece i = i, float (Random.State.int random 4) *. 0.0005, round mod 4 <> 0 && Random.State.int random 3 = 0 in
    let pieces = List.init count piece in
    let work (i, delay, fails) =
      Tasks.waiting (fun () -> Unix.sleepf delay);
      if fails then raise (Piece i) else i in
    let expected = match List.find_opt (fun (_, _, fails) -> fails) pieces with
      | Some (i, _, _) -> Error i
      | None -> Ok (List.init count Fun.id) in
    let found = match Tasks.map ~at_once:(1 + Random.State.int random 4) work pieces with
      | results -> Ok results
      | exception Piece i -> Error i in
    if found <> expected then failwith (Printf.sprintf "round %d gave another answer" round)
  done;
  print_endline "200 rounds of overlapping work gave the same answer as one piece at a time"
