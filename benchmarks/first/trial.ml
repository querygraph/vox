(* One trial per process. Setup and a dry run precede the timed section.
   Allocation sampling runs in a separate process, before spawning
   workers so their allocations inherit the Memprof tracker. *)
open Ground
module P = Aurox.Parallel

let require = Fixture.require

let with_workers mode f =
  match mode with
  | "pool" -> P.with_pool (fun pool -> f (Some pool))
  | "fresh" | "inline" -> f None
  | _ -> invalid_arg "worker mode"

let timed scene ~side ~jobs ~mode ~width ~runs ~phase ~profile =
  let prepared = phase = "prepared" in
  let write = phase = "cold" || phase = "write" in
  let reading = phase <> "write" && phase <> "clock" in
  let reader =
    if reading then Engine.prepare scene ~side ~width ~jobs ~prepared else fun _ () -> () in
  let published = ref 0 in
  let use pool =
    let read = reader pool in
    let run () =
      if write then
        for _ = 1 to (if reading then 1 else width) do
          scene.write !published;
          incr published
        done;
      read () in
    let expected = if prepared || not reading then 0 else width in
    let checked n f =
      let before = audits () in
      f ();
      require "audit count" (audits () - before = expected * n);
      if write then scene.verify (!published - 1) in
    if profile then checked 1 run
    else begin
      checked 1 run;
      Gc.full_major ();
      let times = Array.make runs 0L in
      checked runs (fun () ->
        Timing.span (fun () ->
          for i = 0 to runs - 1 do
            let start = Timing.now () in
            run ();
            Timing.elapsed times i start
          done));
      Timing.samples "latency" times
    end in
  if profile then Meter.allocations (fun _ -> with_workers mode use)
  else with_workers mode use

(* One writer and jobs - 1 independent readers. Every reader uses
   one domain. Each reader owns its vault, counters and sample list.
   We share only the thread-safe store and fixed fixture data. *)
let contend scene ~side ~jobs ~runs ~width =
  let ready = Atomic.make 0 and start = Atomic.make false and stop = Atomic.make false in
  let prepare = Engine.prepare scene ~side ~width:1 ~jobs:1 ~prepared:false in
  let worker () =
    ignore (Atomic.fetch_and_add ready 1);
    while not (Atomic.get start) do Domain.cpu_relax () done;
    let read = prepare None in
    let before = audits () and times = ref [] in
    while not (Atomic.get stop) do
      let t = Timing.now () in
      read ();
      times := Timing.ns t :: !times
    done;
    require "concurrent read" (!times <> [] && audits () - before = List.length !times);
    Array.of_list !times in
  (* TypeSec 1.1.0 predates portable signatures for its Store.t
     callbacks. This benchmark alone uses the standard OCaml domain
     boundary. Restrict it to Store.in_memory and Ranked_store with
     the fixed read-only RBAC policy. Never share a reader or pool. *)
  let spawn = (Domain.spawn [@alert "-do_not_spawn_domains-unsafe_multidomain"]) in
  let readers = List.init (jobs - 1) (fun _ -> spawn worker) in
  let samples = Array.make runs 0L in
  while Atomic.get ready <> jobs - 1 do Domain.cpu_relax () done;
  let reads =
    Timing.span (fun () ->
      Atomic.set start true;
      Fun.protect ~finally:(fun () -> Atomic.set stop true) (fun () ->
        for i = 0 to runs - 1 do
          Unix.sleepf 0.0005;
          let t = Timing.now () in
          for j = 0 to width - 1 do scene.write (i * width + j) done;
          Timing.elapsed samples i t
        done);
      List.map Domain.join readers) in
  scene.verify (runs * width - 1);
  Timing.samples "writer" samples;
  List.iter (Timing.samples "reader") reads

let () =
  match Array.to_list Sys.argv with
  | [_; measurement; side; phase; shape; domains; mode; count; repetitions] ->
      let jobs = int_of_string domains and width = int_of_string count in
      let runs = int_of_string repetitions and profile = measurement = "profile" in
      require "invalid counters" (jobs >= 1 && jobs <= P.capacity && width > 0 && runs > 0);
      require "unknown measurement" (profile || measurement = "time");
      (* Width counts requests for readers, updates per sample for writers. *)
      let read_width = match phase with "write" | "contention" -> 1 | _ -> width in
      let scene = setup shape read_width (Engine.store side) in
      observe ();
      begin match phase with
      | "contention" -> contend scene ~side ~jobs ~runs ~width
      | "prepared" | "read" | "cold" | "write" | "clock" ->
          timed scene ~side ~jobs ~mode ~width ~runs ~phase ~profile
      | _ -> invalid_arg phase
      end;
      print_endline "ok"
  | _ -> invalid_arg "expected measurement, reader, phase, fixture, jobs, mode, width and runs"
