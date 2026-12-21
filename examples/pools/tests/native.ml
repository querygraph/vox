let expected = function
  | None -> None
  | Some n -> if n = max_int then None else Some (n + 1)

let values = [| None; Some (-1); Some min_int; Some 0; Some max_int; Some 41 |]

let reading batch i = values.((batch + i) mod Array.length values)

let batch pool k n =
  let input = Iarray.init n (reading k) in
  let direct = Iarray.map expected input in
  assert (Batches.batch input = direct);
  assert (Batches.repeat pool input = direct);
  assert (Iarray.for_all Fun.id (Batches.correct input));
  assert (Iarray.for_all Fun.id (Batches.verify_batch pool input))

let failure pool low high message =
  let input = Iarray.init 50_000 (fun i ->
    if i = 512 then low else if i = 32_768 then high else Some i) in
  match Batches.require pool input with
  | _ -> assert false
  | exception Invalid_argument s -> assert (s = message)

let () =
  Aurox.Parallel.with_pool (fun pool ->
    let sizes = [0; 1; 255; 256; 257; 2049; 65_537] in
    for k = 0 to 7 do
      List.iter (batch pool k) sizes;
      failure pool None (Some max_int) "missing";
      failure pool (Some max_int) None "limit";
      let next = Batches.require pool (Iarray.init 4097 (fun i -> Some i)) in
      assert (Iarray.length next = 4097);
      Iarray.iteri (fun i x -> assert (x = i + 1)) next
    done);
  print_endline "56 comparisons, 16 ordered errors and 8 recoveries passed"
