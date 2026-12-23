(* Read the application while compiler paths, value identities and
   labels are still available. Capture jobs, grain and the optional pool at both entry points. *)
open Typedtree
open Frontend

let init = Protocol.module_path "Aurox" "Parallel.init"

let scheduler = Protocol.module_path "Aurox" "Scheduler.map"

let signature check name s =
  check s;
  match List.find_map (fun item ->
    match item.sig_desc with
    | Tsig_value v when v.val_name.txt = name ->
        Some (Format.asprintf "%a" Shape.Uid.print v.val_val.val_uid)
    | _ -> None) s.sig_items with
  | Some uid -> uid
  | None -> fail Location.none "missing scheduler declaration for %s" name

(* The typechecker has put every argument in the order of the parameters. Only the two labels of
   the scheduler mean anything afterwards, and those of optional arguments, which a compiled call
   has to repeat. *)
let labels names =
  let label = function
    | Types.Labelled (("jobs" | "grain") as key) -> `String key
    | _ -> `Null in
  let optional = function Types.Optional key -> `String key | _ -> `Null in
  let field name read =
    let keys = List.map read names in
    if List.for_all ((=) `Null) keys then [] else [name, `List keys] in
  field "scheduleLabels" label, field "optional" optional

let settings read name e =
  match e.exp_desc with
  | Texp_constant (Const_int i) when i > 0 -> `Int i
  | Texp_ident _ -> read e
  | _ -> fail e.exp_loc "expected a positive constant or a direct parameter for ~%s" name

let arguments ~annotations ~read name e args =
  let loc = e.exp_loc in
  match args with
  | [Types.Optional "pool",Arg (pool,_);
     Types.Labelled "jobs",Arg (jobs,_);
     Types.Labelled "grain",Arg (grain,_);
     Types.Nolabel,Arg (size,_);
     Types.Nolabel,Arg (callback,_)] ->
      List.iter (fun x -> annotations x.exp_extra) [pool;jobs;grain;callback];
      let handle = match pool.exp_desc with
        | Texp_construct (_,d,_,[],_) when Protocol.is_constructor Predef.path_option "None" d -> []
        | Texp_construct (_,d,_,[_,p],_) when Protocol.is_constructor Predef.path_option "Some" d ->
            ["pool",read p]
        | _ -> fail loc "use a direct ~pool parameter or omit the pool" in
      let fields = ["jobs", settings read "jobs" jobs; "grain", settings read "grain" grain] in
      handle @ fields,size,callback
  | _ -> fail loc "expected a complete %s call" name

let capture ~annotations ~pattern ~read uid e args =
  let fields,size,callback = arguments ~annotations ~read "Aurox.Parallel.init" e args in
  let index,body = match callback.exp_desc with
    | Texp_function {params=[{fp_arg_label=Nolabel;fp_kind=Tparam_pat p;
                               fp_partial=Total;_}];body=Tfunction_body body;_} ->
        pattern p,body
    | _ -> fail callback.exp_loc "expected a one-argument parallel callback" in
  let size = read size in
  ("uid",`String (Format.asprintf "%a" Shape.Uid.print uid)) :: fields @
    ["length",size; "index",index; "body",read body]

let failure annotations loc e =
  annotations e.exp_extra;
  match e.exp_desc with
  | Texp_constant (Const_string (s,_,_)) ->
      (* Preserve bytes even if the argument is not UTF-8. *)
      ["bytes",`List (List.init (String.length s) (fun i -> `Int (Char.code s.[i])))]
  | _ -> fail loc "expected invalid_arg with a literal message"
