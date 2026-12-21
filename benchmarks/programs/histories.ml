(* Two verified sequential entry points and one verified pooled
   implementation. Use a fixed cutoff for the oracle. *)
let size = 262_144
let count = Sys.opaque_identity 100_000

let samples = Iarray.init size (fun i ->
  match i mod 257 with
  | 0 -> min_int
  | 1 -> max_int
  | _ -> (i * 11939 land 65535) - 32768)

let expected = Iarray.mapi (fun i x ->
  if i >= 162_144 && x > 0 then x else 0) samples

let prepare task direct =
  let batch apply () =
    let values = apply count samples in
    if Iarray.length values <> size then failwith "size";
    Iarray.iteri (fun i x ->
      if x <> Iarray.get expected i then failwith "wrong retained reading") values in
  fun use ->
    if direct then use (batch (if task = 0 then Window.recent else Window.positions))
    else Aurox.Parallel.with_pool (fun pool ->
      use (batch (Window.together pool ~jobs:8 ~grain:256)))

let () = Runner.series ~size prepare
