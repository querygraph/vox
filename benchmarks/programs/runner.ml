(* Time steady batches separately from constructing the immutable input. *)
module P = Aurox.Parallel

(* Keep the workload size and grain visible in the measured loop. *)
let[@inline always] run ~size ~depth ~grain ~failure check =
  let jobs = int_of_string Sys.argv.(1) in
  let measurements = int_of_string Sys.argv.(2) in
  if jobs < 0 || jobs > P.capacity || measurements < 0 then invalid_arg "workload";
  let batch ?pool () =
    let results =
      if jobs = 0 then Iarray.init size check
      else P.init ?pool ~jobs ~grain size check in
    if not (Iarray.for_all Fun.id results) then failwith failure in
  let with_runner action =
    if jobs < 2 then action (fun () -> batch ())
    else P.with_pool (fun pool -> action (batch ~pool)) in
  (if measurements = 0 then
    Meter.allocations (fun _ -> with_runner (fun f -> f ()))
  else
    with_runner (fun f ->
      f ();
      Gc.full_major ();
      Timing.span (fun () -> for _ = 1 to measurements do f () done)));
  Printf.printf "%d\n%d\n" size depth

(* A caller can retain workers across the timed batches. Start
   allocation tracking before creating any worker so other domains
   inherit it. Allocation includes setup for a single cold batch. *)
let series ~size prepare =
  let jobs = int_of_string Sys.argv.(1) in
  let runs = int_of_string Sys.argv.(2) in
  let workload = int_of_string Sys.argv.(3) in
  if P.capacity <> max 1 jobs then invalid_arg "worker capacity";
  let use = prepare workload (jobs = 0) in
  (if runs = 0 then Meter.allocations (fun _ -> use (fun batch -> batch ()))
   else use (fun batch ->
     batch ();
     Gc.full_major ();
     Timing.span (fun () -> for _ = 1 to runs do batch () done)));
  Printf.printf "%d\n%d\n" size workload

(* Include worker startup and teardown on every batch. *)
let fresh ~size first second =
  series ~size (fun workload direct ->
    let batch = (if workload = 0 then first else second) direct in
    fun action -> action batch)

(* Compare a verified, pool-using entry point with a sequential map.
   Both run the same caller-side checks on the complete result. *)
let map input ~direct one pooled check =
  let size = Iarray.length input in
  let loop run () =
    let result = run input in
    if Iarray.length result <> size then failwith "length";
    check result in
  fun use ->
    if direct then use (loop (fun xs -> Iarray.init size (fun i -> one (Iarray.get xs i))))
    else P.with_pool (fun pool -> use (loop (pooled pool)))
