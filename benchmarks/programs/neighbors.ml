(* Compare adjacent readings. The oracle walks pairs independently
   of the boundary checks in the two workers. *)
let size = 262_144

let prepare task direct =
  let input = Iarray.init size (fun i ->
    match i mod 67 with
    | 0 -> min_int
    | 1 -> max_int
    | _ -> (97 * i) mod 401 - 200) in
  let read i =
    let x = Iarray.get input i in
    if x < -100 then -100 else if x > 100 then 100 else x in
  let expected = Array.make size 0 in
  for i = 1 to size - 1 do
    let a = read (i - 1) and b = read i in
    expected.(i - task) <- if a < b then b - a else a - b
  done;
  let batch compute () =
    let actual = compute () in
    if Iarray.length actual <> size then failwith "length";
    for i = 0 to size - 1 do
      if Iarray.get actual i <> expected.(i) then failwith "wrong difference"
    done in
  let at i = Iarray.get input i in
  let before i = Signal.change (at (max 0 (Int.pred i))) (at i) in
  let after i = Signal.change (at i) (at (Int.min (succ i) (pred size))) in
  let pooled use f =
    Aurox.Parallel.with_pool (fun pool ->
      use (batch (fun () -> f pool ~jobs:8 ~grain:256 input))) in
  fun use ->
    match task, direct with
    | 0, true -> use (batch (fun () -> Iarray.init size before))
    | 1, true -> use (batch (fun () -> Iarray.init size after))
    | 0, false -> pooled use Signal.before
    | 1, false -> pooled use Signal.after
    | _ -> invalid_arg "workload"

let () = Runner.series ~size prepare
