open Panel

let input n =
  Iarray.init n (fun i ->
    match i mod 5 with
    | 0 -> min_int
    | 1 -> max_int - 1
    | 2 -> max_int
    | 3 -> -1
    | _ -> i)

let check before output =
  let n = Iarray.length before in
  assert (Iarray.length output = n);
  assert (not (correct before (-1) 0));
  assert (not (correct before n 0));
  Iarray.iteri (fun i answer ->
    let x = Iarray.get before i in
    let expected = if x = max_int then x else succ x in
    assert (answer = expected);
    assert (advance x = expected);
    assert (correct before i answer);
    assert (not (correct before i (lnot answer)))) output

let sizes = [0; 1; 2; 15; 16; 17; 255; 256; 257; 32_769]
let settings = [1, 1; 2, 1; 4, 16; 8, 16; 8, 256; max_int, max_int]

let () =
  Aurox.Parallel.with_pool (fun pool ->
    List.iter (fun n ->
      let counts = input n in
      let fixed = press counts in
      check counts fixed;
      List.iter (fun (jobs, grain) ->
        let next a = again pool ~jobs ~grain a in
        check counts (next counts);
        check fixed (next fixed)) settings;
      assert (counts = input n)) sizes);
  print_endline "10 fixed batches and 120 pooled batches passed"
