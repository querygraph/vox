(* Two storage choices share the same collector. Function arguments to
   gather must be the matching standard length/get pair. Recognize the
   entire worker, including the callback after the buffer fills. *)
open Typedtree
open Frontend
open Protocol

let plus_one name = call "+" [var name;int 1]
let successor = plus_one "index"
let cons x xs = ctor Predef.path_list "::" [x;xs]
let absent = pat_ctor Predef.path_option "None" []
let present name = pat_ctor Predef.path_option "Some" [bind name]

let gather =
  let done_ = call "||" [call "=" [var "left";int 0];
                          call "=" [var "chunk";call "Iarray.length" [var "parts"]]] in
  let hidden = invoke "collect" [var "chunk";successor;var "left";var "rev"] in
  let found = invoke "collect" [var "chunk";successor;call "-" [var "left";int 1];
                                cons (var "item") (var "rev")] in
  let advance = invoke "collect" [plus_one "chunk";int 0;var "left";var "rev"] in
  let read = event "readDecision" (invoke "get" [var "part";var "index"]) in
  let next =
    define "part" (event "readPart" (call "Iarray.get" [var "parts";var "chunk"])) @@
    branch (event "checkPart" (call "=" [var "index";invoke "length" [var "part"]]))
      (event "nextPart" advance)
      (Some (cases read [absent,event "passHidden" hidden;
                         present "item",event "takeVisible" found])) in
  let body = fn [bind "chunk";bind "index";bind "left";bind "rev"] @@
    branch (event "checkBudget" done_) (event "finishIds" (call "List.rev" [var "rev"]))
      (Some next) in
  fn [bind "length";bind "get";bind "parts"] @@
  recursive "collect" body @@
  event "beginCollect" (invoke "collect"
    [int 0;int 0;var "limit";ctor Predef.path_list "[]" []])

let visit =
  let error =
    before (guard (call "Option.is_none" [get "failure"])
              (set "failure" (some (var "exception")))) none in
  let store = seq [
    event "keepHit" (invoke "keep" [var "dest";get "kept";var "hit"]);
    event "advanceWrite" (call "incr" [var "kept"])] in
  let cell =
    define "hit" (catch (event "tryRow" (invoke "decide" [var "index"]))
                          (event "keepFirst" error)) @@
    guard (event "hasRoom" (call "&&" [call "<" [get "kept";var "size"];
                                       call "Option.is_some" [var "hit"]])) store in
  fn [bind "lo";bind "hi";bind "size";bind "dest";bind "keep"] @@
  binds [bind "kept",call "ref" [int 0];bind "failure",call "ref" [none]] @@
  before (event "visitPart" (for_ "index" (var "lo") (call "-" [var "hi";int 1]) cell)) @@
  cases (get "failure") [absent,event "succeed" unit;
                         present "error",event "raiseFirst" (call "raise" [var "error"])]

let scan =
  fn [bind "lo";bind "hi"] @@
  define "size" (event "localBound" (call "min" [var "limit";call "-" [var "hi";var "lo"]])) @@
  define "part" (event "emptyPart" (call "Array.make" [var "size";none])) @@
  before (event "fillPart" (invoke "visit"
    [var "lo";var "hi";var "size";var "part";std "Array.set"])) @@
  event "returnPart" (var "part")

let inline =
  let push = fn [bind "list";any;bind "result"] @@
    event "pushHit" (set "list" (cons (call "Option.get" [var "result"]) (get "list"))) in
  define "acc" (event "emptyList" (call "ref" [ctor Predef.path_list "[]" []])) @@
  before (event "fillList" (invoke "visit" [int 0;var "n";var "limit";var "acc";push])) @@
  event "returnList" (call "List.rev" [get "acc"])

let singleton ctx e = match e.exp_desc with
  | Texp_array (Types.Immutable,_,[x],_) -> var "flat" ctx x
  | _ -> fail e.exp_loc "expected a single immutable part"

let select =
  let callback = fn [bind "row"] @@ event "decideAt"
    (invoke "f" [call "Iarray.get" [var "rows";var "row"]]) in
  let single = call "=" [call "min" [var "jobs";Aurox.parallel "capacity"];int 1] in
  let one = call "&&" [single;call ">" [var "grain";int 0]] in
  let launch callee name = labelled callee
    [Optional "pool",var "pool";named "jobs" (var "jobs");named "grain" (var "grain");
     plain (var "n");plain (var name)] in
  let direct =
    define "flat" (event "decideRows" (launch (Aurox.parallel "init") "decide")) @@
    event "readFlat" (invoke "gather" [std "Iarray.length";std "Iarray.get";singleton]) in
  let ranged =
    define "scan" scan @@
    define "parts" (event "decideParts" (launch (global (Aurox.aurox "Scheduler.map")) "scan")) @@
    event "readPartsArray" (invoke "gather" [std "Array.length";std "Array.get";var "parts"]) in
  labelled_fn [Optional "pool",bind "pool";named "jobs" (bind "jobs");
               named "grain" (bind "grain");named "limit" (bind "limit");
               plain (bind "f");plain (bind "rows")] @@
  before (event "checkLimit" (guard (call "<" [var "limit";int 0]) (call "invalid_arg" [string]))) @@
  define "n" (event "rowCount" (call "Iarray.length" [var "rows"])) @@
  define "decide" callback @@
  define "gather" gather @@
  define "visit" visit @@
  branch (event "singleDomain" one) inline
    (Some (branch (event "onePerSlot" (call "=" [var "grain";int 1])) direct (Some ranged)))

let inspect s =
  match s.str_items with
  | [_] ->
      let _,uid,expr = exported s "filter_map" in
      check uid select expr
  | _ -> failwith "unexpected Aurox.Ordered structure"
