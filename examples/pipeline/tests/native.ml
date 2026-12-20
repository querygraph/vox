(* Exercise the two paths with distinct element types and duplicates. *)
let choose fallback = function Some x -> x | None -> fallback
let label x = if x then "loud" else "quiet"

let check xs =
  List.iter (fun d ->
    let f = choose d in
    let values = List.map f xs in
    let names = List.map label values in
    assert (Pipeline.map f xs = values);
    assert (Pipeline.keeps_length f xs);
    assert (Pipeline.defaults d xs = values);
    assert (Pipeline.inverted values = List.map not values);
    assert (Pipeline.once f label xs = names);
    assert (Pipeline.twice f label xs = names)) [false; true]

let rec enumerate n xs =
  check xs;
  if n = 0 then 1
  else 1 + enumerate (n - 1) (None :: xs)
       + enumerate (n - 1) (Some true :: xs)
       + enumerate (n - 1) (Some false :: xs)

let () =
  let count = enumerate 9 [] in
  check (List.init 1024 (fun i -> if i mod 3 = 0 then None else Some (i mod 2 = 0)));
  Printf.printf "%d short lists and one list of length 1024 with both defaults passed\n" count
