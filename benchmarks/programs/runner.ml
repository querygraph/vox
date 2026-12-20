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

(* Run a checked caller which creates its own workers. Pass jobs
   through the runtime's capacity and include the fresh starts. *)
let fresh ~size first second =
  let jobs = int_of_string Sys.argv.(1) in
  let runs = int_of_string Sys.argv.(2) in
  let workload = int_of_string Sys.argv.(3) in
  if Aurox.Parallel.capacity <> max 1 jobs then invalid_arg "worker capacity";
  let batch = (if workload = 0 then first else second) (jobs = 0) in
  (if runs = 0 then Meter.allocations (fun _ -> batch ())
   else begin
     batch ();
     Gc.full_major ();
     Timing.span (fun () -> for _ = 1 to runs do batch () done)
   end);
  Printf.printf "%d\n%d\n" size workload
