(* Consume the entire init function. Slots owns the two outcome paths,
   including the one shared lock. Both dispatch branches run the same
   worker and join before observing either result. *)
open Protocol

let claim =
  let step = event "claim" (call "Atomic.fetch_and_add" [var "cursor";int 1]) in
  let range = labelled (var "range")
    [named "grain" (var "grain");plain (var "n");plain (var "k")] in
  let hi = event "inclusiveStop" (call "-" [var "stop";int 1]) in
  thunk @@
  define "k" step @@
  guard (call "<" [var "k";var "chunks"]) @@
  binds [unboxed_pat [bind "start";bind "stop"],event "range" range] @@
  before (event "fill" (for_ "i" (var "start") hi Slots.fill)) @@
  invoke "claim" [unit]

let extra = call "-" [var "count";int 1]

let fork_join =
  define "spawn" (std "Domain.spawn") @@
  define "workers" (event "fork" (call "List.init" [extra;fn [any] (invoke "spawn" [var "work"])])) @@
  before (invoke "work" [unit]) @@
  event "join" (call "List.iter" [std "Domain.join";var "workers"])

let dispatch =
  event "dispatch" (cases (var "pool") [
    pat_ctor Predef.path_option "Some" [bind "dispatch"],invoke "dispatch" [extra;var "work"];
    pat_ctor Predef.path_option "None" [],fork_join])

let parallel =
  define "cursor" (call "Atomic.make" [int 0]) @@
  Slots.allocate @@
  define "work" (Slots.work claim) @@
  before dispatch Slots.gather

let init =
  let params = [Types.Optional "pool",bind "pool"; named "jobs" (bind "jobs");
                named "grain" (bind "grain");plain (bind "n");plain (bind "f")] in
  let chunks = labelled (var "chunks_fn") [named "grain" (var "grain");plain (var "n")] in
  let count = call "min" [var "chunks";call "min" [var "jobs";var "capacity"]] in
  labelled_fn params @@
  before (guard (call "<" [var "jobs";int 1]) (call "invalid_arg" [string])) @@
  define "chunks" chunks @@
  define "count" count @@
  branch (call "<=" [var "count";int 1]) (call "Iarray.init" [var "n";var "f"]) (Some parallel)

let inspect structure =
  let _,uid,impl = Frontend.exported structure "init" in
  let id name = let id,_,_ = Frontend.exported structure name in id in
  let locals = ["range",id "range";"chunks_fn",id "chunks";"capacity",id "capacity"] in
  check ~locals uid init impl
