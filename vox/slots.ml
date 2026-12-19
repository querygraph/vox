(* Only the owner stores a result. The gather observes slots in index order. *)
open Typedtree
open Frontend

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

let allocate n e =
  match call (path ["Array";"make"]) e with
  | [length;initial] when matches n length ->
      (match (payload "Error" initial).exp_desc with
       | Texp_construct (_,_,_,[_,{exp_desc=Texp_constant (Const_string _);_}],_) -> ()
       | _ -> fail initial.exp_loc "expected inert exception sentinel")
  | _ -> fail e.exp_loc "expected private slot allocation"

let fill slots callback start stop loop =
  match loop.exp_desc with
  | Texp_for {for_dir=Upto;for_id;for_from;for_to;for_body;_} when matches start for_from ->
      (match call (path ["-"]) for_to with
       | [last;one] when matches stop last && integer 1 one ->
           check_store slots callback for_id for_body
       | _ -> fail for_to.exp_loc "expected inclusive stop - 1")
  | _ -> fail loop.exp_loc "expected ascending range loop"

let gather n slots e =
  match call (path ["Iarray";"init"]) e with
  | [length;fn] when matches n length ->
      (match function_body fn with
       | [Nolabel,i],read -> check_read slots (binder i) read
       | _ -> fail fn.exp_loc "expected a function of the index")
  | _ -> fail e.exp_loc "expected order-preserving gather after join"
