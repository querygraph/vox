(* Deliberately narrow first client. A syntactic value with no free
   variables or calls satisfies the deterministic callback contract. *)
open Typedtree
open Frontend

let init = Path.Pdot (Path.Pdot
    (Path.Pident (Ident.create_persistent "Leanox_core"),"Parallel"),"init")

let inspect structure =
  let _,uid,impl = exported structure "indices" in
  let jobs,grain,n,body = match function_body impl with
    | [Labelled "jobs",j;Labelled "grain",g;Nolabel,n],body ->
        binder j,binder g,binder n,body
    | _ -> fail impl.exp_loc "unexpected client interface" in
  match body.exp_desc with
  | Texp_apply (fn,[
        Optional "pool",Arg ({exp_desc=Texp_construct (_,d,_,[],_);_},_);
        Labelled "jobs",Arg (j,_);Labelled "grain",Arg (g,_);
        Nolabel,Arg (len,_);Nolabel,Arg (callback,_)],_,_,_,_)
    when refers init fn && d.cstr_name = "None" &&
      Path.same (Data_types.cstr_res_type_path d) Predef.path_option &&
      matches jobs j && matches grain g && matches n len ->
      (match function_body callback with
       | [Nolabel,i],value when matches (binder i) value ->
           `Assoc ["uid",`String (Format.asprintf "%a" Shape.Uid.print uid);
                   "identity",span callback.exp_loc]
       | _ -> fail callback.exp_loc "expected pure index callback")
  | _ -> fail body.exp_loc "expected fresh-domain Parallel.init"
