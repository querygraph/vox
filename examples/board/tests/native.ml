(* Compare every square of small boards with a list of rows, and visit the corners of the largest. *)
open Board

let () =
  let squares = ref 0 in
  for width = 0 to 12 do
    for height = 0 to 12 do
      let size = { width; height } in
      let rows = List.init height (fun y -> String.init width (fun x -> Char.chr (32 + (((y * 13) + x) mod 95)))) in
      let cells = String.concat "" rows in
      for y = -1 to height do
        for x = -1 to width do
          let expected = if x < 0 || y < 0 || x = width || y = height then '\000' else (List.nth rows y).[x] in
          assert (cell_or size cells ~x ~y ~outside:'\000' = expected);
          assert (leads_back size ~x ~y);
          incr squares
        done
      done
    done
  done;
  let last = most - 1 in
  let size = { width = most; height = most } in
  assert (List.map (fun (x, y) -> position size ~x ~y) [ 0, 0; last, 0; 0, last; last, last ] = [ 0; 9_999; 99_990_000; 99_999_999 ]);
  Printf.printf "%d squares agree\n" !squares
