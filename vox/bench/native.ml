(* Whole-program trials. Validation is a separate invocation so the
   timed run never inherits the reference implementation's heap. *)
module P = Aurox.Parallel
module H = Aurox.Histogram
module R = Leanox_core.Record
module Stream = Leanox_core.Record_stream

let read path = In_channel.with_open_bin path In_channel.input_all

let length = 65_536
let grain = 64
let block = 65_536

(* Each group of eight chunks has exactly the same total iteration
   count in both cases. Skew places most of it in one chunk. *)
let cost skew i =
  if not skew then 256
  else if i / grain mod 8 = 0 then 2041 else 1

let work skew i =
  let x = ref (i + 1) in
  for _ = 1 to cost skew i do
    x := (!x * 48271 + 1) land 0x3fff_ffff
  done;
  !x

let schedule ~jobs ~pool skew =
  P.init ~pool ~jobs ~grain length (work skew)

let limit = 4096

let decide i =
  let value = work false i in
  if value land 7 = 0 then Some value else None

let select ~jobs ~pool rows =
  Aurox.Ordered.filter_map ~pool ~jobs ~grain ~limit decide rows

let count ~jobs input = H.Fresh.count ~jobs ~grain:block input

let records ~jobs input consume =
  Stream.iter ~jobs (Stream.string input) consume

exception Bad of int

let validate ~jobs path =
  (* Compare every item before timing. In this extra pass we can also
     observe which domains actually took work without a shared counter. *)
  let check_schedule pool skew =
    let run i = (work skew i, (Domain.self () :> int)) in
    let seen = Hashtbl.create 8 in
    let a = P.init ~pool ~jobs ~grain length run in
    Iarray.iteri (fun i (result, id) ->
      if result <> work skew i then failwith "scheduler value";
      Hashtbl.replace seen id ()) a;
    Hashtbl.length seen in
  P.with_pool (fun pool ->
    let uniform = check_schedule pool false in
    let fail i = if i = 5 || i = 11 then raise (Bad i) else i in
    (match P.init ~pool ~jobs ~grain:3 12 fail with
     | exception Bad 5 -> ()
     | _ -> failwith "error order");
    let skew = check_schedule pool true in
    let rows = Iarray.init length Fun.id in
    let prefix = List.take limit (List.filter_map decide (Iarray.to_list rows)) in
    if List.length prefix <> limit || select ~jobs ~pool rows <> prefix then
      failwith "ordered selection";
    let input = read path in
    let expected =
      String.split_on_char '\n' input |> List.rev |>
      (function "" :: tl -> tl | other -> other) |>
      List.rev_map R.decode |> Array.of_list in
    let lines = ref 0 in
    records ~jobs input (fun line item ->
      incr lines;
      if line <> !lines || expected.(line - 1) <> item then
        failwith "record order or contents");
    if !lines <> Array.length expected then failwith "missing record";
    Printf.printf "uniform %d skew %d records %d first_error 5\n" uniform skew !lines)

let arrays ~jobs skew runs =
  P.with_pool (fun pool ->
    for _ = 1 to runs do
      let a = schedule ~jobs ~pool skew in
      Printf.printf "%d\n" (Iarray.fold_left ( + ) 0 a)
    done)

let ordered ~jobs rows runs =
  P.with_pool (fun pool ->
    for _ = 1 to runs do
      let ids = select ~jobs ~pool rows in
      Printf.printf "%d\n" (List.fold_left ( + ) 0 ids)
    done)

let decode ~jobs input runs =
  for _ = 1 to runs do
    let sum = ref 0 in
    records ~jobs input (fun line item ->
      let id = match item with
        | R.Application (i,_,_) | R.Binder {id=i;_} -> i
        | R.Json _ -> 0
        | R.Invalid msg -> failwith msg in
      sum := (!sum * 31 + line + id) land 0x3fff_ffff);
    Printf.printf "%d\n" !sum
  done

let histogram ~jobs input runs =
  for _ = 1 to runs do
    Iarray.iter (Printf.printf "%d\n") (count ~jobs input)
  done

let allocations run =
  (* A post-join Gc.stat can miss allocations by terminated domains.
     Count observed words in a separate run. Workers inherit the profile. *)
  let words = Atomic.make 0 in
  let add (a : Gc.Memprof.allocation) =
    ignore (Atomic.fetch_and_add words a.n_samples);
    None in
  let tracker = {Gc.Memprof.null_tracker with alloc_minor=add; alloc_major=add} in
  let profile = Gc.Memprof.start ~sampling_rate:1. ~callstack_size:0 tracker in
  run 1;
  Gc.Memprof.stop ();
  Gc.Memprof.discard profile;
  Printf.eprintf "allocated %d\n" (Atomic.get words * (Sys.word_size / 8))

let measure run runs =
  let start = Unix.gettimeofday () and cpu = Sys.time () in
  run runs;
  let cpu = Sys.time () -. cpu and wall = Unix.gettimeofday () -. start in
  Printf.eprintf "work %.9f %.9f\n" wall cpu

let workload ~jobs mode path =
  match mode with
  | "uniform" | "skew" -> arrays ~jobs (mode = "skew")
  | "ordered" -> ordered ~jobs (Iarray.init length Fun.id)
  | "reader" -> decode ~jobs (read path)
  | "histogram" -> histogram ~jobs (read path)
  | _ -> invalid_arg mode

let () =
  match Array.to_list Sys.argv with
  | [_; "capacity"] -> Printf.printf "%d\n" (Domain.recommended_domain_count ())
  | [_; "validate"; jobs; path] -> validate ~jobs:(int_of_string jobs) path
  | [_; "profile"; mode; jobs; path] ->
    allocations (workload ~jobs:(int_of_string jobs) mode path)
  | [_; mode; jobs; runs; path] ->
    let jobs = int_of_string jobs and runs = int_of_string runs in
    if jobs < 1 || runs < 1 then invalid_arg "positive jobs and runs required";
    if mode = "application" then histogram ~jobs (read path) runs
    else measure (workload ~jobs mode path) runs
  | _ -> invalid_arg "workload, jobs, runs, input required"
