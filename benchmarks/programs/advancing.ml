(* Validation may apply to many uses of one immutable snapshot.
   Compare a fresh check on every batch with one outside the loop. *)
let size = 262_144

let counters = Iarray.init size (fun i ->
  match i mod 257 with
  | 0 -> min_int
  | 1 -> max_int - 1
  | _ -> i - 10_000)

let expected = Iarray.map (fun x -> Int64.(to_int (succ (of_int x)))) counters

let check () =
  if not (Counters.usable counters) then failwith "invalid input"

let prepare task direct =
  if task = 0 then check ();
  let batch f () =
    if task = 1 then check ();
    let values = f counters in
    if Iarray.length values <> size then failwith "length";
    Iarray.iteri (fun i x ->
      if Iarray.get expected i <> x then failwith "wrong value") values in
  fun use ->
    if direct then use (batch Counters.increment)
    else Aurox.Parallel.with_pool (fun pool ->
      use (batch (Counters.batch pool ~jobs:8 ~grain:256)))

let () = Runner.series ~size prepare
