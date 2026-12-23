(* Compare every number, on every sorted list with up to 20 lines, with a scan. *)
open Directory

let () =
  let count = ref 0 in
  let compare_ numbers =
    let book = Iarray.of_list (List.map (fun number -> { number; name = string_of_int number }) numbers) in
    let ask number =
      let expected = if List.mem number numbers then string_of_int number else "Unknown" in
      assert (caller book number = expected);
      incr count in
    List.iter ask ([ min_int; max_int ] @ List.init 45 (fun i -> i - 2)) in
  for length = 0 to 20 do compare_ (List.init length (fun i -> 2 * i)) done;
  compare_ [ min_int; -1; 0; max_int ];
  Printf.printf "%d numbers looked up\n" !count
