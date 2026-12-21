open Band

let limits = [min_int; min_int + 1; -2; -1; 0; 1; 2; max_int - 1; max_int]

let check pool r =
  let values = Iarray.of_list limits in
  let expect n =
    if not r.active || n < r.start || n >= r.stop then n else n + 1 in
  let result = Iarray.map expect values in
  Iarray.iteri (fun i n ->
    assert (next r n = Iarray.get result i);
    assert (exact r n)) values;
  List.iter (fun (jobs, grain) ->
    assert (batch pool ~jobs ~grain r values = result);
    assert (Iarray.for_all Fun.id (audit pool ~jobs ~grain r values));
    assert (batch pool ~jobs ~grain r [: :] = [: :]))
    [1, 1; 2, 1; 4, 2; 8, 4; max_int, max_int]

let () =
  Aurox.Parallel.with_pool (fun pool ->
    List.iter (fun start ->
      List.iter (fun stop ->
        List.iter (fun active -> check pool { start; stop; active })
          [false; true]) limits) limits);
  print_endline "162 bands, 1458 scalar inputs, 810 batch settings passed"
