open Channel

let check xs =
  let contents = List.filter_map Fun.id xs in
  let packed = Pack.compact xs in
  assert (Pack.full xs);
  assert (Pack.contents xs = contents);
  assert (packed = List.map Option.some contents);
  assert (Pack.compact packed = packed)

let rec lists n xs =
  check xs;
  if n > 0 then
    List.iter (fun x -> lists (n - 1) (x :: xs)) [None; Some (-1); Some 4]

let () =
  List.iter (fun sample ->
    assert (agrees sample);
    assert (usable sample = Option.is_some (value sample)))
    [Missing; Reading "elm"; Conflict ("oak", "ash")];
  List.iter (fun x ->
    List.iter (fun y ->
      assert (available x y);
      assert (prefer x y = (if Option.is_some x then x else y)))
      [None; Some "b"])
    [None; Some "a"];
  lists 8 [];
  check [None; Some ""; Some ""; None; Some "oak"; None];
  check (List.init 16_384 (fun i -> if i mod 3 = 0 then None else Some i));
  print_endline "all 9841 short lists and two extra cases passed"
