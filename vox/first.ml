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

let pick choices ctx e =
  let rec find = function
    | [] -> fail e.exp_loc "unrecognized loop operand"
    | (name,rule) :: next ->
        match rule ctx e with
        | () -> ctx.record name e.exp_loc
        | exception Failure _ -> find next
  in find choices

let count = pick ["sameQuota",var "left";"spendOne",call "-" [var "left";int 1]]
let push = pick ["keepHit",ctor Predef.path_list "::" [var "hit";var "rev"];
                 "loseHit",var "rev"]
let restore = pick ["restoreOrder",done_;"reverseOrder",var "rev"]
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

let inspect s =
  match s.str_items with
  | [{str_desc=Tstr_value (Nonrecursive,[_]);_}] ->
      let _,uid,body = exported s "select" in
      check uid select body
  | _ -> failwith "unexpected Aurox.First structure"
