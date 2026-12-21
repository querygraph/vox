(* Verified scalar calls over independent statements. This driver
   owns the outer schedule, the input generator and the oracle. *)
type account = { opening : int; entries : int iarray; deposits : int; balance : int }

let make i =
  let opening = if i mod 8 = 0 then max_int - 1 else i in
  let entries = Iarray.init 1024 (fun j ->
    match i land 15, j with
    | 0, 0 -> min_int
    | 1, 1 -> max_int
    | _ -> ((i * 257 + j * 12_389) land 65_535) - 32_768) in
  let deposits = ref 0 and balance = ref (Int64.of_int opening) in
  Iarray.iter (fun x ->
    if x >= 0 then begin
      incr deposits;
      balance := Int64.min (Int64.of_int max_int) (Int64.add !balance (Int64.of_int x))
    end) entries;
  { opening; entries; deposits = !deposits; balance = Int64.to_int !balance }

let () =
  let size = 1024 and task = int_of_string Sys.argv.(3) in
  let accounts = Iarray.init size make in
  let check i =
    let { opening; entries; deposits; balance } = Iarray.get accounts i in
    match task with
    | 0 -> Ledger.count entries = deposits
    | 1 -> Ledger.valid opening entries && Ledger.total opening entries = balance
    | _ -> invalid_arg "ledger task" in
  Runner.run ~size ~depth:task ~grain:8 ~failure:"ledger" check
