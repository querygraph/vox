let sizes = [0; 1; 2; 7; 8; 9; 255; 256; 257; 4099]
let settings = [1, 1; 2, 8; 4, 1; 8, 256; max_int, max_int]
let values = [: min_int; -101; -100; -99; -60; -1; 0; 1; 80; 99; 100; 101; max_int :]

let clip n = if n < -100 then -100 else if n > 100 then 100 else n
let distance x y = if x < y then y - x else x - y

let check pool n =
  let input = Iarray.init n (fun i -> Iarray.get values (i mod Iarray.length values)) in
  (* Walk adjacent pairs once. No clamped index is needed at either end. *)
  let deltas = Array.make n 0 in
  for i = 1 to n - 1 do
    deltas.(i) <- distance (clip (Iarray.get input (i - 1))) (clip (Iarray.get input i))
  done;
  List.iter (fun (jobs, grain) ->
    let prior = Signal.before pool ~jobs ~grain input in
    let ahead = Signal.after pool ~jobs ~grain input in
    assert (Iarray.length prior = n && Iarray.length ahead = n);
    for i = 0 to n - 1 do
      assert (Iarray.get prior i = deltas.(i));
      let expected = if i + 1 = n then 0 else deltas.(i + 1) in
      assert (Iarray.get ahead i = expected)
    done)
    settings

let () =
  Iarray.iter (fun x ->
    Iarray.iter (fun y ->
      assert (Signal.change x y = distance (clip x) (clip y)))
      values)
    values;
  Aurox.Parallel.with_pool (fun pool -> List.iter (check pool) sizes);
  print_endline "169 reading pairs and 100 batches passed"
