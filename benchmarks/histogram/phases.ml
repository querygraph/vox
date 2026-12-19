(* Time the shipped functor by wrapping its scheduler. A callback returns
   its timestamps in the slot it already owns. The coordinator aggregates
   them only after completion, so no two workers touch a shared clock log. *)
module H = Aurox.Histogram
module P = Aurox.Parallel
module S = Aurox.Scheduler

external now : unit -> int = "vox_clock_ns" [@@noalloc]

let grain = 65_536
let before = ref 0 and window = ref 0 and after = ref 0
let probe = ref 0 and reduce = ref 0 and write = ref 0
let effort = ref 0 and domains = ref 0
let start = ref 0 and mapped = ref 0

let span total a b =
  if a < 0 || b < a then failwith "unusable clock";
  total := !total + b - a

module Timed (M : S.S) = struct
  let map_ranges ~jobs ~grain n f =
    let run lo hi =
      let t = now () in
      let value = f lo hi in
      let stop = now () in
      (t, stop, (Domain.self () :> int), value) in
    let parts = M.map_ranges ~jobs ~grain n run in
    let finished = now () in
    let first = ref max_int and last = ref min_int in
    let seen = Hashtbl.create 8 in
    let result = Iarray.map (fun (a, b, id, value) ->
      first := min a !first;
      last := max b !last;
      span effort a b;
      Hashtbl.replace seen id ();
      value) parts in
    domains := !domains + Hashtbl.length seen;
    span before !start !first;
    span window !first !last;
    span after !last finished;
    mapped := now ();
    span probe finished !mapped;
    result
end

let repeat ~jobs runs input count =
  for _ = 1 to runs do
    Iarray.iter (Printf.printf "%d\n") (count ~jobs ~grain input)
  done

let instrument ~jobs runs input count =
  for _ = 1 to runs do
    start := now ();
    let bins = count ~jobs ~grain input in
    let ready = now () in
    span reduce !mapped ready;
    Iarray.iter (Printf.printf "%d\n") bins;
    span write ready (now ())
  done

let run ~jobs runs input (module M : S.S) trace =
  if trace then
    let module Measured = H.Make (Timed (M)) in
    instrument ~jobs runs input Measured.count
  else
    let module Control = H.Make (M) in
    repeat ~jobs runs input Control.count

let () =
  let jobs = int_of_string Sys.argv.(2) and runs = int_of_string Sys.argv.(3) in
  let t0 = now () in
  let input = In_channel.with_open_bin Sys.argv.(4) In_channel.input_all in
  let t1 = now () in
  (match Sys.argv.(1) with
   | "fresh" -> repeat ~jobs runs input H.Fresh.count
   | "trace-fresh" -> run ~jobs runs input (module S.Fresh) true
   | "reuse" | "trace-reuse" ->
     P.with_pool (fun pool ->
       let module Reuse = struct
         let map_ranges ~jobs ~grain n f =
           P.init ~pool ~jobs ~grain:1 (P.chunks ~grain n) (fun k ->
             let #(lo, hi) = P.range ~grain n k in
             f lo hi)
       end in
       run ~jobs runs input (module Reuse) (Sys.argv.(1) = "trace-reuse"))
   | _ -> invalid_arg "mode");
  let t2 = now () in
  flush stdout;
  let t3 = now () in
  let other = t2 - t1 - !before - !window - !after - !probe - !reduce - !write in
  Printf.eprintf "%d %d %d %d %d %d %d %d %d %d %d %d\n"
    (t3-t0) (t1-t0) !before !window !after !probe !reduce !write
    (t3-t2) other !effort !domains
