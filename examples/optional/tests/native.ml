let compare_one xs i =
  let in_bounds = 0 <= i && i < Iarray.length xs in
  let result = if in_bounds then Some (Iarray.get xs i) else None in
  assert (Lookup.exact xs i);
  assert (Lookup.lookup xs i = result);
  assert (Lookup.safe xs i);
  let next = match result with
    | Some x when x < max_int -> Some (x + 1)
    | None | Some _ -> None in
  assert (Lookup.next xs i = next)

let check_step x =
  assert (Lookup.advances x);
  let expected = if x = max_int then None else Some (x + 1) in
  assert (Lookup.step (Some x) = expected);
  assert (Readings.bump (Some x) = expected)

let check_array xs =
  let data = Iarray.of_list xs in
  let len = Iarray.length data in
  let positions = [min_int; -1; 0; 1; len - 1; len; len + 1; max_int] in
  List.iter (compare_one data) positions;
  let sparse = Iarray.init len (fun i ->
    if i mod 3 = 0 then None else Some (Iarray.get data i)) in
  List.iter (fun i ->
    List.iter (fun j -> assert (Cell.same sparse i j)) positions) positions

let check_batch n =
  let good = Iarray.init n (fun i -> Some (i - n / 2)) in
  let sparse = Iarray.init n (fun i ->
    match i mod 6 with
    | 0 -> None
    | 1 -> Some min_int
    | 2 -> Some (max_int - 1)
    | 3 -> Some max_int
    | _ -> Iarray.get good i) in
  let answers = Readings.batch sparse in
  let proofs = Readings.correct sparse in
  let strict = Readings.require good in
  List.iter (fun length -> assert (length = n))
    [Iarray.length answers; Iarray.length proofs; Iarray.length strict];
  for i = 0 to n - 1 do
    let expected = match Iarray.get sparse i with
      | Some x when x <> max_int -> Some (x + 1)
      | _ -> None in
    assert (Iarray.get answers i = expected);
    assert (Iarray.get proofs i);
    assert (Iarray.get strict i = i - n / 2 + 1)
  done

let check_first first second expected =
  let a = Iarray.init 32_769 (fun i ->
    if i = 255 then first else if i = 16_384 then second else Some 41) in
  match Readings.require a with
  | _ -> failwith "expected a missing reading or an overflow limit"
  | exception Invalid_argument msg -> assert (msg = expected)

let () =
  assert (Lookup.step None = None && Readings.bump None = None);
  let limits = [min_int; min_int + 1; -1; 0; 1; max_int - 1; max_int] in
  List.iter check_step limits;
  List.iter check_array [[]; [0]; [max_int]; limits; List.init 1031 (fun i -> i)];
  List.iter check_batch [0; 1; 255; 256; 257; 511; 512; 513; 8192; 65_537];
  check_first None (Some max_int) "missing";
  check_first (Some max_int) None "limit";
  assert (Lookup.lookup (Iarray.of_list ["oak"; "ash"]) 1 = Some "ash");
  print_endline "40 indices, 320 pairs, 10 batches and both error orders passed"
