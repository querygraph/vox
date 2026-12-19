(* Check the small module language of this client. The closed structures
   prevent rebinding a name through an include or a second definition. *)
open Typedtree
open Frontend
open Protocol

let aurox = module_path "Aurox"
let parallel name = global (aurox ("Parallel." ^ name))

let signature declaration =
  let mismatch () = fail declaration.mtd_loc "expected Scheduler.S.map_ranges" in
  let arrow label ty = match ty.ctyp_desc with
    | Ttyp_arrow (actual,arg,_,rest,_) when actual = label -> arg,rest
    | _ -> mismatch () in
  let int_arg label ty =
    let arg,rest = arrow label ty in
    match arg.ctyp_desc with
    | Ttyp_constr (p,_,[]) when Path.same p Predef.path_int -> rest
    | _ -> mismatch () in
  match declaration.mtd_type with
  | Some {mty_desc=Tmty_signature {sig_items=[{sig_desc=Tsig_value v;_}];_};_}
    when declaration.mtd_name.txt = "S" && v.val_name.txt = "map_ranges" && v.val_prim = [] ->
      let callback,output = v.val_desc |> int_arg (Labelled "jobs")
        |> int_arg (Labelled "grain") |> int_arg Nolabel |> arrow Nolabel in
      let element = callback |> int_arg Nolabel |> int_arg Nolabel in
      (match element.ctyp_desc,output.ctyp_desc with
       | Ttyp_var (Some a,None),
         Ttyp_constr (p,_,[{ctyp_desc=Ttyp_var (Some b,None);_}])
           when Path.same p Predef.path_iarray && a = b -> Path.Pident declaration.mtd_id
       | _ -> mismatch ())
  | _ -> mismatch ()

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
      let ty = signature declaration in
      let id,uid,expr = exported s "map" in
      `Assoc ["ranges",check uid map expr;
              "fresh",adapter ty id "Fresh" false fresh;
              "pooled",adapter ty id "Pooled" true pooled]
  | _ -> failwith "unexpected Aurox scheduler structure"

let count schedule =
  let zeros = call "Array.make" [int 256;int 0] in
  let bin a = call "Array.get" [var a;var "key"] in
  let add a n = call "Array.set" [var a;var "key";call "+" [bin a;n]] in
  let increment =
    define "key" (event "readByte" (call "Char.code"
      [call "String.get" [var "input";var "index"]])) @@
    event "incBin" (add "bins" (int 1)) in
  let partial =
    fn [bind "lo";bind "hi"] @@
    define "bins" (event "zeroPrivate" zeros) @@
    seq [event "visitBytes" (for_ "index" (var "lo") (call "-" [var "hi";int 1]) increment);
         event "handOff" (var "bins")] in
  let reduce = fn [bind "bins"] @@
    event "eachKey" (for_ "key" (int 0) (int 255) (event "addBin" (add "result" (bin "bins")))) in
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

let histogram s =
  match s.str_items with
  | [f;fresh;pooled] ->
      let make,program = implementation "Make" functor_body f in
      instance make "Fresh" fresh;
      instance make "Pooled" pooled;
      program
  | _ -> failwith "unexpected Aurox histogram structure"

let interface s =
  let matches ty name item =
    match item.sig_desc with
    | Tsig_module {md_name={txt=Some n;_};md_type={mty_desc=Tmty_ident (p,_);_};_}
      when n = name && Path.same p ty -> ()
    | _ -> fail item.sig_loc "expected Scheduler.%s : S" name in
  match s.sig_items with
  | [{sig_desc=Tsig_modtype declaration;_};fresh;pooled] ->
      let ty = signature declaration in
      matches ty "Fresh" fresh;
      matches ty "Pooled" pooled
  | _ -> failwith "unexpected Scheduler interface"
