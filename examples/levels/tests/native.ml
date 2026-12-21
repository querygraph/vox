let values = [: min_int; -1; 0; 1; 50; 99; 100; 101; max_int :]
let sizes = [0; 1; 2; 7; 8; 9; 255; 256; 257; 4099]
let settings = [1, 1; 2, 8; 4, 1; 8, 256; max_int, max_int]

let check pool n =
  let input = Iarray.init n (fun i -> Iarray.get values (i mod Iarray.length values)) in
  let expected = Iarray.map (fun x -> Int.max 0 (Int.min 100 x)) input in
  let dark = Iarray.map (fun x -> 100 - x) expected in
  List.iter (fun (jobs, grain) ->
    assert (Levels.normalize pool ~jobs ~grain input = expected);
    assert (Levels.invert pool ~jobs ~grain input = dark))
    settings

let () =
  for n = -1000 to 1000 do
    assert (Levels.clip n = Int.max 0 (Int.min 100 n))
  done;
  Aurox.Parallel.with_pool (fun pool -> List.iter (check pool) sizes);
  print_endline "2001 scalar inputs and 100 batches passed"
