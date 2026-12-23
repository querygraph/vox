(* Accept only the early, pure list traversal. The meaning of the
   decision is an explicit premise of the application theorem. *)
open Typedtree
open Frontend
open Protocol

let nil = ctor Predef.path_list "[]" []
let nil_pat = pat_ctor Predef.path_list "[]" []
let cons_pat = pat_ctor Predef.path_list "::" [bind "row";bind "tail"]
let miss_pat = pat_ctor Predef.path_option "None" []
let hit_pat = pat_ctor Predef.path_option "Some" [bind "hit"]
let done_ = call "List.rev" [var "rev"]

let count = choice ["sameQuota",var "left";"spendOne",call "-" [var "left";int 1]]
let push = choice ["keepHit",ctor Predef.path_list "::" [var "hit";var "rev"];
                 "loseHit",var "rev"]
let restore = choice ["restoreOrder",done_;"reverseOrder",var "rev"]
let decision =
  cases (event "choose" (invoke "decide" [var "row"])) [
    miss_pat,event "onMiss" (invoke "scan" [count;var "rev";var "tail"]);
    hit_pat,event "onHit" (invoke "scan" [count;push;var "tail"])]
let step =
  fn [bind "left";bind "rev";bind "pending"] @@
  branch (call "=" [var "left";int 0]) (event "whenFull" restore)
    (Some (cases (var "pending") [
       nil_pat,event "whenEmpty" restore;
       cons_pat,decision]))
let select =
  labelled_fn [named "limit" (bind "limit");plain (bind "decide");plain (bind "rows")] @@
  before (event "nonnegative" (guard (call "<" [var "limit";int 0])
      (call "invalid_arg" [string]))) @@
  recursive "scan" step @@
  event "beginRows" (invoke "scan" [var "limit";nil;var "rows"])

let batch =
  let which = choice ["requestIndex",var "index";"firstIndex",int 0] in
  let budget = choice ["requestLimit",var "limit";"noResults",int 0] in
  let run = fn [bind "index"] @@
    binds [tuple_pat [bind "limit";bind "decide"],
           event "lookup" (call "Iarray.get" [var "requests";which])] @@
    event "search" (labelled (var "select")
      [named "limit" budget;plain (var "decide");plain (var "rows")]) in
  labelled_fn [Optional "pool",bind "pool";named "jobs" (bind "jobs");named "grain" (bind "grain");
               plain (bind "view");plain (bind "requests")] @@
  define "rows" (event "readView" (app (global (Aurox.aurox "Snapshot.read")) [var "view"])) @@
  event "init" (labelled (Aurox.parallel "init")
    [Optional "pool",var "pool";named "jobs" (var "jobs");named "grain" (var "grain");
     plain (call "Iarray.length" [var "requests"]);plain run])

let inspect s =
  match s.str_items with
  | [{str_desc=Tstr_value (Nonrecursive,[_]);_};
     {str_desc=Tstr_value (Nonrecursive,[_]);_}] ->
      let select_id,uid,body = exported s "select" in
      let _,batch_uid,batch_body = exported s "batch" in
      ["first",check uid select body;
       "batch",check ~locals:["select",select_id] batch_uid batch batch_body]
  | _ -> failwith "unexpected Aurox.First structure"
