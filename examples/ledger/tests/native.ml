(* Derive the answers independently. Even twice max_int fits in Int64. *)
let raised balance credit =
  let sum = Int64.add (Int64.of_int balance) (Int64.of_int (max 0 credit)) in
  Int64.to_int (Int64.min sum (Int64.of_int max_int))

let check xs =
  let expected = Iarray.to_list xs |> List.filter (fun x -> x >= 0) |> List.length in
  if Ledger.count xs <> expected then failwith "wrong count";
  if Ledger.valid (-1) xs then failwith "negative opening balance";
  List.iter (fun opening ->
    if not (Ledger.valid opening xs) then failwith "missing input";
    let expected = ref opening in
    for i = 0 to Iarray.length xs - 1 do
      expected := raised !expected (Iarray.get xs i)
    done;
    if Ledger.total opening xs <> !expected then failwith "wrong balance")
    [0; 1; max_int / 2; max_int - 1; max_int]

let values = [min_int; min_int + 1; -1; 0; 1; 2; max_int - 1; max_int]

let () =
  let cases = ref 0 in
  let run xs = check xs; incr cases in
  let rec enumerate n acc =
    run (Iarray.of_list acc);
    if n > 0 then List.iter (fun x -> enumerate (n - 1) (x :: acc)) values in
  enumerate 4 [];
  run (Iarray.init 262_144 (fun i -> (i mod 257) - 128));
  Printf.printf "%d counts and %d balances passed\n" !cases (!cases * 5)
