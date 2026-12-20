open Badge

let rec check = function
  | [] -> ()
  | b :: rest ->
      assert (not (admitted (suspend b)));
      assert (unchanged b && blocked b);
      assert ((suspend b).owner = b.owner);
      assert ((transfer b "new").owner = "new");
      check rest

let () =
  let all =
    List.concat_map (fun role ->
      List.concat_map (fun current ->
        List.map (fun frozen ->
          let b = issue (role, current, frozen) role current frozen in
          assert (correct b.owner role current frozen);
          assert (admitted b = (current && not frozen && role <> Visitor));
          b) [false; true]) [false; true])
      [Visitor; Member; Operator]
  in
  check all;
  let count = ref 0 in
  let rec test remaining xs =
    incr count;
    assert (closed xs);
    assert (owners (suspend_all xs) = owners xs);
    assert (List.for_all (fun b -> b.frozen) (suspend_all xs));
    if remaining > 0 then List.iter (fun b -> test (remaining - 1) (b :: xs)) all
  in
  test 4 [];
  Printf.printf "12 badges and %d lists passed\n" !count
