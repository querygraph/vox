(* Check the small module language of this client. The closed structures
   prevent rebinding a name through an include or a second definition. *)
open Typedtree
open Frontend
open Protocol

let aurox = module_path "Aurox"
let parallel name = global (aurox ("Parallel." ^ name))

let config = [named "jobs" (var "jobs");named "grain" (var "grain")]
let parameters = [named "jobs" (bind "jobs");named "grain" (bind "grain")]
let inputs = parameters @ [plain (bind "length");plain (bind "f")]

let map =
  let chunk = [named "grain" (var "grain");plain (var "length")] in
  let callback =
    fn [bind "index"] @@
    binds [unboxed_pat [bind "lo";bind "hi"],event "rangeOf"
             (labelled (parallel "range") (chunk @ [plain (var "index")]))] @@
    event "visitRange" (invoke "f" [var "lo";var "hi"]) in
  labelled_fn ((Optional "pool",bind "pool") :: inputs) @@
  define "count" (event "rangeCount" (labelled (parallel "chunks") chunk)) @@
  event "mapIndices" (labelled (parallel "init")
    [Optional "pool",var "pool";named "jobs" (var "jobs");named "grain" (int 1);
     plain (var "count");plain callback])

let implementation name body item =
  match item.str_desc with
  | Tstr_module {mb_id=Some id;mb_expr;_} when Ident.name id = name -> body id mb_expr
  | _ -> fail item.str_loc "expected module %s" name

let adapter ty map_id name wrapped =
  let apply pool = labelled (var "map")
    ((Optional "pool",pool) :: config @ [plain (var "length");plain (var "f")]) in
  let body = if wrapped then
    event "usePool" (app (parallel "with_pool") [fn [bind "pool"] (apply (some (var "pool")))])
    else event "useFresh" (apply none) in
  implementation name @@ fun _ m ->
    match m.mod_desc with
    | Tmod_constraint ({mod_desc=Tmod_structure ({str_items=[_];_} as s);_},_,
                       Tmodtype_explicit ({mty_desc=Tmty_ident (actual,_);_},_),Tcoerce_none)
      when Path.same actual ty ->
        let _,uid,expr = exported s "map_ranges" in
        check ~locals:["map",map_id] uid (labelled_fn inputs body) expr
    | _ -> fail m.mod_loc "expected direct implementation of Scheduler.S"

let scheduler s =
  match s.str_items with
  | [{str_desc=Tstr_modtype declaration;_};_;fresh;pooled] ->
      let ty = Signatures.ranges declaration in
      let id,uid,expr = exported s "map" in
      `Assoc ["ranges",check uid map expr;
              "fresh",adapter ty id "Fresh" false fresh;
              "pooled",adapter ty id "Pooled" true pooled]
  | _ -> failwith "unexpected Aurox scheduler structure"

let count schedule =
  let zeros = call "Array.make" [int 256;int 0] in
  let bin a = call "Array.get" [var a;var "key"] in
  let outside = call "||" [call "<" [var "lo";int 0];
    call "||" [call "<" [var "hi";var "lo"];
               call ">" [var "hi";call "String.length" [var "input"]]]] in
  let increment =
    let value = call "Array.unsafe_get" [var "bins";var "key"] in
    fn [bind "index"] @@
    define "key" (event "readByte" (call "Char.code"
      [call "String.unsafe_get" [var "input";var "index"]])) @@
    event "incBin" (call "Array.unsafe_set" [var "bins";var "key";call "+" [value;int 1]]) in
  let scan =
    let offset = function
      | 0 -> var "cursor"
      | n -> call "+" [var "cursor";int n] in
    let step n =
      let visit k = invoke "add" [offset k] in
      seq (List.init n visit @ [invoke "scan" [offset n]]) in
    fn [bind "cursor"] @@
    branch (event "groupFits" (call ">=" [call "-" [var "hi";var "cursor"];int 4]))
      (event "visitFour" (step 4))
      (Some (event "visitTail" (guard (call "<" [var "cursor";var "hi"]) (step 1)))) in
  let partial =
    fn [bind "lo";bind "hi"] @@
    before (event "checkRange" (guard outside (call "invalid_arg" [string]))) @@
    define "bins" (event "zeroPrivate" zeros) @@
    define "add" increment @@
    recursive "scan" scan @@
    seq [event "beginScan" (invoke "scan" [var "lo"]);
         event "handOff" (var "bins")] in
  let reduce = fn [bind "bins"] @@
    event "eachKey" (for_ "key" (int 0) (int 255) @@
      event "addBin" (call "Array.set" [var "result";var "key";call "+" [bin "result";bin "bins"]])) in
  labelled_fn (parameters @ [plain (bind "input")]) @@
  define "partial" partial @@
  define "parts" (event "awaitParts" (labelled (global (Path.Pdot (Path.Pident schedule,"map_ranges")))
    (config @ [plain (call "String.length" [var "input"]);plain (var "partial")]))) @@
  define "result" (event "zeroOutput" zeros) @@
  seq [event "foldParts" (call "Iarray.iter" [reduce;var "parts"]);
       event "publishBins" (call "Iarray.of_array" [var "result"])]

let functor_body id m =
  match m.mod_desc with
  | Tmod_functor (Named (Some arg,_,{mty_desc=Tmty_ident (p,_);_},_),
                  {mod_desc=Tmod_structure ({str_items=[_];_} as s);_},_)
    when Path.same p (aurox "Scheduler.S") ->
      let _,uid,expr = exported s "count" in
      id,check uid (count arg) expr
  | _ -> fail m.mod_loc "expected functor over Scheduler.S"

let instance make name =
  implementation name @@ fun _ m ->
    (* OxCaml strengthens the argument to an alias. Require the same
       path for the expression, the alias and this particular instance. *)
    match m.mod_desc with
    | Tmod_apply ({mod_desc=Tmod_ident (Pident f,_);_},
                  {mod_desc=Tmod_constraint ({mod_desc=Tmod_ident (arg,_);_},_,
                     Tmodtype_implicit,Tcoerce_alias (_,target,Tcoerce_none));_},
                  Tcoerce_none,_,_)
      when Ident.same f make && Path.same arg target && Path.same arg (aurox ("Scheduler." ^ name)) -> ()
    | _ -> fail m.mod_loc "expected Make(Scheduler.%s)" name

(* A caller-owned pool changes the lifetime of the workers, never the
   accumulator. Check the anonymous functor argument before accepting
   the call through the resulting local module. *)
let with_pool make =
  let body ctx e = match e.exp_desc with
    | Texp_letmodule (Some id,_,_,
        {mod_desc=Tmod_apply ({mod_desc=Tmod_ident (Pident f,_);_},
          {mod_desc=Tmod_structure ({str_items=[_];_} as s);_},
          Tcoerce_none,_,_);_},result) when Ident.same f make ->
        let _,_,mapper = exported s "map_ranges" in
        labelled_fn inputs (event "forwardPool" (labelled (global (aurox "Scheduler.map"))
          ((Optional "pool",some (var "pool")) :: config @
           [plain (var "length");plain (var "f")]))) ctx mapper;
        event "runCounter" (labelled (global (Path.Pdot (Pident id,"count")))
          (config @ [plain (var "input")])) ctx result
    | _ -> fail e.exp_loc "expected application of the histogram functor" in
  labelled_fn (named "pool" (bind "pool") :: parameters @ [plain (bind "input")]) body

let histogram s =
  match s.str_items with
  | [f;fresh;pooled;_] ->
      let make,program = implementation "Make" functor_body f in
      instance make "Fresh" fresh;
      instance make "Pooled" pooled;
      let _,uid,expr = exported s "count_with_pool" in
      ["histogram",program;"reuse",check uid (with_pool make) expr]
  | _ -> failwith "unexpected Aurox histogram structure"
