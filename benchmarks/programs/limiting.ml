(* Both workers have a verified direct reference. Also compare every
   answer with the fixed limits used for this input. *)
let size = 262_144
let lower = Sys.opaque_identity (-20_000)
let upper = Sys.opaque_identity 20_000
let samples = Iarray.init size (fun i ->
  match i mod 257 with
  | 0 -> min_int
  | 1 -> max_int
  | _ -> (i * 11_939 land 65_535) - 32_768)

let limited =
  Iarray.map (fun x ->
    if x < -20_000 then -20_000
    else if x > 20_000 then 20_000
    else x) samples

let changed =
  Iarray.mapi (fun i x ->
    if Iarray.get limited i = x then None else Some x) samples

let prepare task direct =
  let batch reference f () =
    let result = f lower upper samples in
    if Iarray.length result <> size then failwith "length";
    Iarray.iteri (fun i x ->
      if Iarray.get reference i <> x then failwith "different sample") result in
  fun use ->
    if task = 1 then
      use (batch changed (if direct then Limiter.clipped else Limiter.audit))
    else if direct then
      use (batch limited Limiter.direct)
    else
      Aurox.Parallel.with_pool (fun pool ->
        use (batch limited (Limiter.limit pool ~jobs:8 ~grain:256)))

let () = Runner.series ~size prepare
