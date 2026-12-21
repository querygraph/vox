(* The first success allocates a private table with the right layout
   for this result type. No caller can see a seed value left by a failed
   callback. A worker reduces errors privately, then reports once. *)
open Typedtree
open Frontend
open Protocol

let empty _ e = match e.exp_desc with
  | Texp_array (Types.Mutable _,_,[],_) -> ()
  | _ -> fail e.exp_loc "expected empty mutable array"

let protect body = call "Mutex.protect" [var "lock";thunk body]
let vacant name = call "=" [call "Array.length" [get name];int 0]

let earlier =
  fn [bind "best";bind "i";bind "ex"] @@
  guard (call "<" [var "i";call "fst" [get "best"]])
    (set "best" (tuple [var "i";var "ex"]))

let allocate body =
  define "lock" (call "Mutex.create" [unit]) @@
  define "slots" (call "ref" [empty]) @@
  define "clear" (event "sentinel" (tuple [var "n";ctor Predef.path_exn "Failure" [string]])) @@
  define "first" (call "ref" [var "clear"]) @@
  define "record" (event "minimum" earlier) body

let save =
  let create =
    guard (vacant "slots")
      (set "slots" (event "allocate" (call "Array.make" [var "n";var "value"]))) in
  before (guard (vacant "values")
            (set "values" (event "acquire" (protect (before create (get "slots")))))) @@
  event "store" (call "Array.set" [get "values";var "i";var "value"])

let record target = invoke "record" [var target;var "i";var "ex"]

let fill ctx e = match e.exp_desc with
  | Texp_match (run,_,[ok;error],[],Total) ->
      event "callback" (invoke "f" [var "i"]) ctx run;
      (match ok.c_lhs.pat_desc,ok.c_guard,ok.c_cont with
       | Tpat_value p,None,None -> save (bind "value" ctx (p :> pattern)) ok.c_rhs
       | _ -> fail ok.c_lhs.pat_loc "expected one value pattern");
      (match error.c_lhs.pat_desc,error.c_guard,error.c_cont with
       | Tpat_exception p,None,None ->
           event "remember" (record "problem") (bind "ex" ctx p) error.c_rhs
       | _ -> fail error.c_lhs.pat_loc "expected one exception pattern")
  | _ -> fail e.exp_loc "expected eager callback and exception handler"

let read_error name = binds [tuple_pat [bind "i";bind "ex"],get name]
let failed = guard (call "<" [var "i";var "n"])

let work claim =
  thunk @@
  define "values" (call "ref" [empty]) @@
  define "problem" (call "ref" [var "clear"]) @@
  recursive "claim" claim @@
  before (invoke "claim" [unit]) @@
  event "report" (read_error "problem" (failed (protect (record "first"))))

let gather =
  read_error "first" @@
  before (event "propagate" (failed (call "raise" [var "ex"]))) @@
  event "gather" (call "Iarray.of_array" [get "slots"])
