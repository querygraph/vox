(* Recognize the sole caller and both branches of the bounded gather.
   The filtered-out case must keep the same budget and accumulator. *)
open Typedtree
open Frontend
open Protocol

let select =
  let next = call "+" [var "index";int 1] in
  let cons x xs = ctor Predef.path_list "::" [x;xs] in
  let gather =
    let done_ = call "||" [call "=" [var "left";int 0];call "=" [var "index";var "n"]] in
    let hidden = invoke "collect" [next;var "left";var "rev"] in
    let found = invoke "collect"
      [next;call "-" [var "left";int 1];cons (var "item") (var "rev")] in
    let read = event "readDecision" (call "Iarray.get" [var "decisions";var "index"]) in
    fn [bind "index";bind "left";bind "rev"] @@
    branch (event "checkBudget" done_) (event "finishIds" (call "List.rev" [var "rev"]))
      (Some (cases read [
        pat_ctor Predef.path_option "None" [],event "passHidden" hidden;
        pat_ctor Predef.path_option "Some" [bind "item"],event "takeVisible" found])) in
  let callback = fn [bind "row"] @@ event "decideAt"
    (invoke "f" [call "Iarray.get" [var "rows";var "row"]]) in
  labelled_fn [Optional "pool",bind "pool";named "jobs" (bind "jobs");
               named "grain" (bind "grain");named "limit" (bind "limit");
               plain (bind "f");plain (bind "rows")] @@
  before (event "checkLimit" (guard (call "<" [var "limit";int 0]) (call "invalid_arg" [string]))) @@
  define "n" (event "rowCount" (call "Iarray.length" [var "rows"])) @@
  define "decisions" (event "decideRows" (labelled (Aurox.parallel "init")
    [Optional "pool",var "pool";named "jobs" (var "jobs");named "grain" (var "grain");
     plain (var "n");plain callback])) @@
  recursive "collect" gather @@
  event "beginCollect" (invoke "collect" [int 0;var "limit";ctor Predef.path_list "[]" []])

let inspect s =
  match s.str_items with
  | [_] ->
      let _,uid,expr = exported s "filter_map" in
      check uid select expr
  | _ -> failwith "unexpected Aurox.Ordered structure"
