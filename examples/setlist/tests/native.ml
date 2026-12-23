(* Compare every list of up to five songs with a loop that keeps the time. *)
open Setlist

let lengths = [ -1; 0; 1; 2; 3; max_int ]

let rec lists n = if n = 0 then [ [] ] else [] :: List.concat_map (fun rest -> List.map (fun x -> x :: rest) lengths) (lists (n - 1))

let expected room lengths =
  let left = ref room in
  let take x = if 0 <= x && x <= !left then (left := !left - x; true) else false in
  List.filter take lengths

let () =
  let count = ref 0 in
  let compare_ lengths room =
    let songs = List.map (fun seconds -> { title = "song"; seconds }) lengths in
    assert (List.map (fun song -> song.seconds) (choose room songs) = expected room lengths);
    incr count in
  List.iter (fun lengths -> List.iter (compare_ lengths) [ 0; 1; 3; 4; max_int ]) (List.sort_uniq compare (lists 5));
  Printf.printf "%d shows planned\n" !count
