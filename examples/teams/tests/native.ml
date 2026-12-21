open Badge

let badge i =
  let role = match i mod 3 with 0 -> Visitor | 1 -> Member | _ -> Operator in
  issue i role (i mod 2 = 0) (i mod 4 >= 2)

let () =
  let count = ref 0 and visits = ref 0 in
  let sizes = [0; 1; 7; 8; 9; 63; 64; 65; 2048] in
  Aurox.Parallel.with_pool (fun pool ->
    List.iter (fun n ->
      let input = Iarray.init n (fun i ->
        List.init ((i * 13) mod 33) (fun j -> badge (i * 100 + j))) in
      let output = Roster.freeze pool input in
      let checks = Roster.review pool input in
      assert (Iarray.length output = n && Iarray.length checks = n);
      Iarray.iteri (fun i team ->
        let before = Iarray.get input i in
        assert (Iarray.get checks i);
        List.iter2 (fun old b ->
          assert (b = { old with frozen = true });
          assert (not (admitted b));
          incr visits) before team;
        incr count) output) sizes;
    let xs = List.init 1024 badge in
    let teams = [: xs; []; xs :] in
    assert (Iarray.for_all Fun.id (Roster.review pool teams));
    assert (Roster.freeze pool teams = Iarray.map suspend_all teams));
  List.iter (fun n ->
    assert (Iarray.for_all Fun.id (Roster.singles (Iarray.init n badge)))) sizes;
  Printf.printf "%d teams and %d badges passed\n" !count !visits
