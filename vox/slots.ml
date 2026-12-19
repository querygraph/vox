(* Identify the local array and the two operations on it. This classifies
   fragments of init, without assuming the dispatcher runs them correctly. *)
open Typedtree
open Frontend

let matches id e =
  match e.exp_desc with
  | Texp_ident {path=Pident actual;_} -> Ident.same id actual
  | _ -> false

let path names = List.fold_left (fun p name -> Path.Pdot (p,name)) stdlib names

let call fn e =
  match e.exp_desc with
  | Texp_apply ({exp_desc=Texp_ident {path=p;_};_},args,_,_,_,_) when Path.same p fn ->
      List.map (function
        | Types.Nolabel,Arg (a,_) -> a
        | _ -> fail e.exp_loc "unexpected label on %s" (Path.name p)) args
  | _ -> []

let result name d =
  d.Data_types.cstr_name = name &&
  Path.same (Data_types.cstr_res_type_path d) (path ["result"])

let payload name e =
  match e.exp_desc with
  | Texp_construct (_,d,_,[_,x],_) when result name d -> x
  | _ -> fail e.exp_loc "expected Stdlib.%s" name

let argument name case =
  match case.c_lhs.pat_desc,case.c_guard,case.c_cont with
  | Tpat_value p,None,None ->
      (match (p :> pattern).pat_desc with
       | Tpat_construct (_,d,_,[_,x],None) when result name d -> binder x
       | _ -> fail case.c_lhs.pat_loc "expected Stdlib.%s pattern" name)
  | _ -> fail case.c_lhs.pat_loc "unexpected result case"

let check_store slots callback index e =
  match call (path ["Array";"set"]) e with
  | [array;i;rhs] when matches slots array && matches index i ->
      (match rhs.exp_desc with
       | Texp_try (ok,[{c_lhs;c_rhs;c_cont=None;c_guard=None}],[]) ->
           let ex = binder c_lhs in
           (match call (Pident callback) (payload "Ok" ok) with
            | [arg] when matches index arg && matches ex (payload "Error" c_rhs) -> ()
            | _ -> fail rhs.exp_loc "expected outcome of callback at loop index")
       | _ -> fail rhs.exp_loc "expected callback exception handler")
  | _ -> fail e.exp_loc "expected exactly one store at the loop index"

let check_read slots index e =
  match e.exp_desc with
  | Texp_match (read,_,[ok;error],[],Total) ->
      (match call (path ["Array";"get"]) read,call (path ["raise"]) error.c_rhs with
       | [array;i],[ex] when matches slots array && matches index i &&
           matches (argument "Ok" ok) ok.c_rhs && matches (argument "Error" error) ex -> ()
       | _ -> fail e.exp_loc "gather must preserve values and raise recorded exceptions")
  | _ -> fail e.exp_loc "expected exhaustive result match"

let collect select body =
  let hits = ref [] in
  let base = Tast_iterator.default_iterator in
  let expr self e =
    Option.iter (fun x -> hits := x :: !hits) (select e);
    base.expr self e in
  let iter = {base with expr} in
  iter.expr iter body;
  !hits

let single name select body =
  match collect select body with
  | [x] -> x
  | _ -> fail body.exp_loc "expected exactly one %s" name

let inspect structure =
  let _,uid,impl = exported structure "init" in
  let range,_,_ = exported structure "range" in
  let n,callback,body = match impl.exp_desc with
    | Texp_function {params=[_;_;_;{fp_kind=Tparam_pat n;_};{fp_kind=Tparam_pat f;_}];
                     body=Tfunction_body body;_} -> binder n,binder f,body
    | _ -> fail impl.exp_loc "unexpected init interface" in
  let slots,scope,allocation = single "slot allocation" (fun e ->
    match e.exp_desc with
    | Texp_let (Nonrecursive,[{vb_pat;vb_expr;_}],scope) ->
        (match call (path ["Array";"make"]) vb_expr with
         | [length;initial] when matches n length ->
             ignore (payload "Error" initial);
             Some (binder vb_pat,scope,vb_expr.exp_loc)
         | _ -> None)
    | _ -> None) body in
  let loop = single "range loop" (fun e ->
    match e.exp_desc with
    | Texp_let (Nonrecursive,
        [{vb_pat={pat_desc=Tpat_unboxed_tuple [None,a,_;None,b,_];_};
          vb_expr={exp_desc=Texp_apply ({exp_desc=Texp_ident {path=Pident r;_};_},_,_,_,_,_);_};_}],
        {exp_desc=Texp_sequence (loop,_,_);_}) when Ident.same range r ->
        (match loop.exp_desc with
         | Texp_for {for_dir=Upto;for_id;for_from;for_to;for_body;_} when matches (binder a) for_from ->
             (match call (path ["-"]) for_to with
              | [stop;{exp_desc=Texp_constant (Const_int 1);_}] when matches (binder b) stop ->
                  check_store slots callback for_id for_body;
                  Some loop.exp_loc
              | _ -> fail for_to.exp_loc "expected inclusive stop - 1")
         | _ -> fail loop.exp_loc "expected ascending range loop")
    | _ -> None) scope in
  let gather = single "order-preserving gather" (fun e ->
    match call (path ["Iarray";"init"]) e with
    | [length;{exp_desc=Texp_function {params=[{fp_kind=Tparam_pat i;_}];
               body=Tfunction_body read;_};_}] when matches n length ->
        check_read slots (binder i) read;
        Some e.exp_loc
    | _ -> None) scope in
  (* The recognized write and read each reference the array once. *)
  let refs = collect (fun e -> if matches slots e then Some e.exp_loc else None) scope in
  if List.length refs <> 2 then fail scope.exp_loc "unexpected slot access or escaped writable alias";
  `Assoc ["uid",`String (Format.asprintf "%a" Shape.Uid.print uid);
          "allocate",span allocation;"fill",span loop;"gather",span gather]
