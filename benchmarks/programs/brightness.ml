(* Time checked clamping and inversion over the same immutable input.
   The oracle uses min and max, including both machine extremes. *)
let size = 262_144

let prepare task direct =
  let input = Iarray.init size (fun i ->
    match i mod 67 with
    | 0 -> min_int
    | 1 -> max_int
    | _ -> i mod 201 - 50) in
  let expected = Iarray.map (fun x ->
    let light = Int.min 100 (Int.max 0 x) in
    if task = 0 then light else 100 - light) input in
  let batch compute () =
    let actual = compute () in
    if Iarray.length actual <> size then failwith "length";
    for i = 0 to size - 1 do
      if Iarray.get actual i <> Iarray.get expected i then failwith "wrong level"
    done in
  let pooled use f =
    Aurox.Parallel.with_pool (fun pool ->
      use (batch (fun () -> f pool ~jobs:8 ~grain:256 input))) in
  fun use ->
    match task, direct with
    | 0, true -> use (batch (fun () -> Iarray.map Levels.clip input))
    | 1, true -> use (batch (fun () -> Iarray.map (fun n ->
        let dark = 100 - Levels.clip n in
        assert (0 <= dark && dark <= 100);
        dark) input))
    | 0, false -> pooled use Levels.normalize
    | 1, false -> pooled use Levels.invert
    | _ -> invalid_arg "workload"

let () = Runner.series ~size prepare
