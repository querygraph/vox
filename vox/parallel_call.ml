(* Read the application while compiler paths, value identities and
   labels are still available. Only the scheduler owns output cells. *)
open Typedtree
open Frontend

let init = Protocol.module_path "Aurox" "Parallel.init"

let signature s =
  Signatures.parallel s;
  match List.find_map (fun item ->
    match item.sig_desc with
    | Tsig_value v when v.val_name.txt = "init" ->
        Some (Format.asprintf "%a" Shape.Uid.print v.val_val.val_uid)
    | _ -> None) s.sig_items with
  | Some uid -> uid
  | None -> fail Location.none "expected an init declaration in the parallel signature"

let labels loc names =
  let label = function
    | Types.Nolabel -> `Null
    | Types.Labelled (("jobs" | "grain") as key) -> `String key
    | _ -> fail loc "only ~jobs and ~grain can be labelled parameters" in
  let keys = List.map label names in
  if List.for_all ((=) `Null) keys then [] else ["scheduleLabels", `List keys]

let settings read name e =
  match e.exp_desc with
  | Texp_constant (Const_int i) when i > 0 -> `Int i
  | Texp_ident _ -> read e
  | _ -> fail e.exp_loc "expected a positive constant or a direct parameter for ~%s" name

let capture ~annotations ~pattern ~read uid e args =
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
      let index,body = match callback.exp_desc with
        | Texp_function {params=[{fp_arg_label=Nolabel;fp_kind=Tparam_pat p;
                                   fp_partial=Total;_}];body=Tfunction_body body;_} ->
            pattern p,body
        | _ -> fail callback.exp_loc "expected a one-argument parallel callback" in
      let size = read size in
      handle @ ["uid", `String (Format.asprintf "%a" Shape.Uid.print uid);
       "jobs", settings read "jobs" jobs; "grain", settings read "grain" grain;
       "length", size; "index", index; "body", read body]
  | _ -> fail loc "expected a complete Aurox.Parallel.init call"

let failure annotations loc e =
  annotations e.exp_extra;
  match e.exp_desc with
  | Texp_constant (Const_string (s,_,_)) ->
      (* Preserve bytes even if the argument is not UTF-8. *)
      ["bytes",`List (List.init (String.length s) (fun i -> `Int (Char.code s.[i])))]
  | _ -> fail loc "expected invalid_arg with a literal message"
