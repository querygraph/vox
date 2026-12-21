(* Each index has two possible stores. The value array is private to
   the batch. Workers acquire the same exception array under one lock
   and remember it locally. Observation follows the join. *)
open Typedtree
open Frontend

let unit_value e =
  match e.exp_desc with
  | Texp_construct (_,d,_,[],_) -> d.cstr_name = "()"
  | _ -> false

let unit_body e =
  match function_body e with
  | [Nolabel,{pat_desc=Tpat_construct (_,d,_,[],None);_}],body when d.cstr_name = "()" -> body
  | _ -> fail e.exp_loc "expected a unit function"

let delayed e =
  match e.exp_desc with
  | Texp_lazy body -> body
  | _ -> fail e.exp_loc "expected a private suspension"

let forced id e =
  match call (path ["Lazy";"force"]) e with
  | [x] -> matches id x
  | _ -> false

let check_array n e =
  match call (path ["Array";"make"]) e with
  | [length;initial] when matches n length -> initial
  | _ -> fail e.exp_loc "expected private slot allocation"

let allocate n body =
  let slots,allocation,body = binding Nonrecursive body in
  let initial = check_array n allocation in
  (match call (path ["failwith"]) (delayed initial) with
   | [{exp_desc=Texp_constant (Const_string _);_}] -> ()
   | _ -> fail initial.exp_loc "expected inert value sentinel");
  let lock,create,body = binding Nonrecursive body in
  (match call (path ["Mutex";"create"]) create with
   | [arg] when unit_value arg -> ()
   | _ -> fail create.exp_loc "expected private error lock");
  let failures,table,body = binding Nonrecursive body in
  let empty = check_array n (delayed table) in
  (match empty.exp_desc with
   | Texp_construct (_,d,_,[_,{exp_desc=Texp_constant (Const_string _);_}],_)
     when d.cstr_name = "Failure" -> ()
   | _ -> fail empty.exp_loc "expected inert error sentinel");
  allocation.exp_loc,slots,lock,failures,body

let acquire lock failures body =
  let errors,fetch,body = binding Nonrecursive body in
  match call (path ["Mutex";"protect"]) (delayed fetch) with
  | [mutex;fn] when matches lock mutex && forced failures (unit_body fn) ->
      errors,body
  | _ -> fail fetch.exp_loc "expected the shared exception array under its lock"

let store target index e =
  match call (path ["Array";"set"]) e with
  | [array;i;rhs] when target array && matches index i -> rhs
  | _ -> fail e.exp_loc "expected exactly one store at the loop index"

let check_value slots index case =
  match case.c_lhs.pat_desc,case.c_guard,case.c_cont with
  | Tpat_value p,None,None ->
      let value = binder (p :> pattern) in
      let rhs = store (matches slots) index case.c_rhs in
      (match call (path ["Lazy";"from_val"]) rhs with
       | [x] when matches value x -> ()
       | _ -> fail rhs.exp_loc "expected the evaluated callback value")
  | _ -> fail case.c_lhs.pat_loc "expected one value pattern"

let check_exception errors index case =
  match case.c_lhs.pat_desc,case.c_guard,case.c_cont with
  | Tpat_exception p,None,None ->
      let ex = binder p in
      let rhs = store (forced errors) index case.c_rhs in
      if not (matches ex rhs) then fail rhs.exp_loc "expected the original exception"
  | _ -> fail case.c_lhs.pat_loc "expected one exception pattern"

let check_store (slots,errors) callback index e =
  match e.exp_desc with
  | Texp_match (run,_,[ok;error],[],Total) ->
      (match call (Pident callback) run with
       | [arg] when matches index arg -> ()
       | _ -> fail run.exp_loc "expected callback at loop index");
      check_value slots index ok;
      check_exception errors index error
  | _ -> fail e.exp_loc "expected eager callback and exception handler"

let read target index e =
  match call (path ["Array";"get"]) e with
  | [array;i] when target array && matches index i -> ()
  | _ -> fail e.exp_loc "expected the slot at the gather index"

let check_read (slots,failures) index e =
  let result,get,observe = binding Nonrecursive e in
  read (matches slots) index get;
  match observe.exp_desc with
  | Texp_ifthenelse (test,success,Some failure) ->
      (match call (path ["Lazy";"is_val"]) test with
       | [x] when matches result x && forced result success -> ()
       | _ -> fail test.exp_loc "expected the evaluated result");
      (match call (path ["raise"]) failure with
       | [error] -> read (forced failures) index error
       | _ -> fail failure.exp_loc "expected to raise the saved exception")
  | _ -> fail observe.exp_loc "expected a choice between two outcomes"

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
