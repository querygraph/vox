let endpoints = Iarray.of_list [min_int; min_int + 1; -1; 0; 1; max_int - 1; max_int]

let check_counter x =
  let expected = if x < max_int then x + 1 else max_int in
  assert (Rate.saturate x = expected);
  assert (Rate.forward x);
  if Rate.room x then begin
    assert (Rate.step x = expected);
    assert (Rate.advanced x expected);
    assert (Rate.undo x)
  end

let check_batch n =
  let values = Iarray.init n (fun i ->
    Iarray.get endpoints (i mod Iarray.length endpoints))
  in
  let answers = Counts.batch values in
  let correct = Counts.correct values in
  assert (Iarray.length answers = n && Iarray.length correct = n);
  for i = -1 to n do
    let valid = 0 <= i && i < n in
    assert (Index.valid values i = valid);
    assert (Counts.valid values i = valid);
    if valid then begin
      let x = Iarray.get values i in
      assert (Index.find values i = Some x);
      assert (Index.read values i = x);
      assert (Counts.read values i = x);
      assert (Counts.selected values i x);
      assert (Iarray.get answers i = x);
      assert (Iarray.get correct i)
    end else
      assert (Index.find values i = None)
  done

let () =
  Iarray.iter check_counter endpoints;
  for x = -32768 to 32767 do check_counter x done;
  List.iter check_batch [0; 1; 2; 255; 256; 257; 1024; 2049; 8193];
  let words = Iarray.of_list ["low"; "high"] in
  assert (Index.find words 1 = Some "high");
  assert (Index.find words min_int = None);
  assert (Index.find words max_int = None);
  print_endline "65536 small integers, 7 endpoints, 9 batches and strings passed"
