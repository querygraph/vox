let count i =
  match i mod 8 with
  | 0 -> 0
  | 1 -> min_int
  | 2 -> max_int
  | 3 -> 1
  | _ -> i + 1

let check n =
  let xs = Iarray.init n count in
  let batch = Dispatch.batch xs in
  let correct = Dispatch.correct xs in
  assert (Iarray.length batch = n);
  assert (Iarray.length correct = n);
  for i = 0 to n - 1 do
    let x = count i in
    let expected = if x > 0 then Some (x - 1) else None in
    assert (Shelf.take xs i = x);
    assert (Catalog.find xs i = Some x);
    assert (Catalog.available xs i = (x > 0));
    assert (Catalog.exact xs i);
    assert (Iarray.get batch i = expected);
    assert (Iarray.get correct i)
  done;
  List.iter (fun i ->
    assert (Catalog.find xs i = None);
    assert (not (Catalog.available xs i));
    assert (Catalog.exact xs i)) [min_int; -1; n; max_int];
  let valid = Iarray.init n (fun i -> i + 1) in
  Iarray.iteri (fun i x -> assert (i = x)) (Dispatch.require valid)

let failure i j first =
  let xs = Iarray.init 4096 (fun k -> if k = i then 0 else if k = j then -1 else 1) in
  match Dispatch.require xs with
  | _ -> failwith "expected a failure"
  | exception Invalid_argument message -> assert (message = first)

let () =
  List.iter check [0; 1; 2; 255; 256; 257; 1023; 1024; 1025; 8193];
  assert (Catalog.find (Iarray.of_list ["ink"; "pen"]) 1 = Some "pen");
  failure 128 4095 "empty";
  failure 4095 128 "negative";
  print_endline "stock updates, catalog and exception order passed"
