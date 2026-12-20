(* Two 63-bit signed inputs and their sum or difference fit in Int64.
   Compare the checked operations with arithmetic in the wider type. *)
let wide = Int64.of_int
let narrow = Int64.to_int

let saturate n =
  if n > wide max_int then max_int
  else if n < wide min_int then min_int
  else narrow n

let edges =
  [| min_int; min_int + 1; min_int + 1024; -1024; -256; -1; 0; 1;
     2; 127; 254; 255; 256; max_int - 1024; max_int - 1; max_int |]

let sample i =
  if i < Array.length edges then edges.(i)
  else (if i mod 2 = 0 then min_int + i else max_int - i)

let check_arithmetic () =
  for i = 0 to 255 do
    let x = sample i in
    assert (Share.indivisible x);
    assert (Window.byte x);
    assert (Window.clamp x = min 255 (max 0 x));
    assert (Adjust.reverse x = saturate (Int64.neg (wide x)));
    for j = 0 to 255 do
      let y = sample j in
      let sum = Int64.add (wide x) (wide y) in
      let difference = Int64.sub (wide x) (wide y) in
      assert (Adjust.add x y = saturate sum);
      assert (Adjust.add y x = saturate sum);
      assert (Adjust.plus x y = narrow sum);
      assert (Adjust.minus x y = narrow difference);
      assert (Adjust.undo x y)
    done
  done

let check_window n =
  let a = Iarray.init n (fun i -> i) in
  let cases = [min_int; min_int + 1; -1; 0; 1; 2; n / 2; n - 1;
               n; n + 1; max_int - 1; max_int] in
  List.iter (fun start ->
    List.iter (fun len ->
      List.iter (fun i ->
        let valid =
          start >= 0 && len >= 0 && Int64.add (wide start) (wide len) <= wide n
          && i >= 0 && i < len in
        let expected = if valid then narrow (Int64.add (wide start) (wide i)) else -1 in
        assert (Window.get a start len i (-1) = expected)) cases) cases) cases

let check_batch n =
  let a = Iarray.init n (fun i -> sample (i mod 256)) in
  let b = Iarray.init (max 0 (n - 1)) (fun i -> sample ((i / 256) mod 256)) in
  let inspect deltas =
    let result = Adjust.shift a deltas in
    assert (Iarray.length result = n);
    for i = 0 to n - 1 do
      let d = if i < Iarray.length deltas then Iarray.get deltas i else 0 in
      let expected = saturate (Int64.add (wide (Iarray.get a i)) (wide d)) in
      assert (Iarray.get result i = expected)
    done in
  inspect a;
  inspect b;
  List.iter (fun d ->
    let holds = Adjust.monotone a d in
    assert (Iarray.length holds = n && Iarray.for_all Fun.id holds))
    [min_int; -1; 0; 1; max_int]

let () =
  check_arithmetic ();
  assert (Window.get (Iarray.of_list ["left"; "right"]) 1 1 0 "" = "right");
  List.iter check_window [0; 1; 3; 5; 9; 64; 4096];
  List.iter check_batch [0; 1; 1023; 1024; 1025; 65537];
  print_endline "65536 pairs, 12096 windows, 42 batches"
