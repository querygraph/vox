(* Structural translation of the supported init protocol. Consume every
   expression on the fresh-domain path, including the worker's tail call.
   No unexamined expression may capture the worker, cursor or output. *)
open Typedtree
open Frontend

let require e test msg = if not test then fail e.exp_loc "%s" msg

let unit_call work e =
  match call (Pident work) e with
  | [{exp_desc=Texp_construct (_,d,_,[],_);_}] when d.cstr_name = "()" -> ()
  | _ -> fail e.exp_loc "expected direct worker invocation"

let binary name left right e =
  match call (path [name]) e with
  | [x;y] -> left x && right y
  | _ -> false

let invocation id grain args e =
  match e.exp_desc with
  | Texp_apply (fn,(Types.Labelled "grain",Arg (g,_))::rest,_,_,_,_) when
      matches id fn && matches grain g && List.compare_lengths args rest = 0 && List.for_all2 (fun id -> function
        | Types.Nolabel,Arg (a,_) -> matches id a
        | _ -> false) args rest -> ()
  | _ -> fail e.exp_loc "expected %s with original arguments" (Ident.name id)

let claim_loop range grain n chunks slots callback cursor work fn =
  let params,body = function_body fn in
  (match params with
   | [Nolabel,{pat_desc=Tpat_construct (_,d,_,[],None);_}] when d.cstr_name = "()" -> ()
   | _ -> fail fn.exp_loc "expected unit worker");
  let k,claim,branch = binding Nonrecursive body in
  (match call (path ["Atomic";"fetch_and_add"]) claim with
   | [cell;step] when matches cursor cell && integer 1 step -> ()
   | _ -> fail claim.exp_loc "expected unit increment of private cursor");
  match branch.exp_desc with
  | Texp_ifthenelse (test,{exp_desc=Texp_let (Nonrecursive,
      [{vb_pat={pat_desc=Tpat_unboxed_tuple [None,a,_;None,b,_];_};vb_expr;_}],live);_},None)
      when binary "<" (matches k) (matches chunks) test ->
      invocation range grain [n;k] vb_expr;
      let loop,again = sequence live in
      Slots.fill slots callback (binder a) (binder b) loop;
      unit_call work again;
      claim.exp_loc,loop.exp_loc
  | _ -> fail branch.exp_loc "expected guarded claim and range"

let extra count = binary "-" (matches count) (integer 1)

let fork_join count work e =
  let spawn,fn,body = binding Nonrecursive e in
  require fn (refers (path ["Domain";"spawn"]) fn) "expected Domain.spawn";
  let handles,fork,rest = binding Nonrecursive body in
  (match call (path ["List";"init"]) fork with
   | [amount;fn] when extra count amount ->
       (match function_body fn with
        | [Nolabel,{pat_desc=Tpat_any;_}],body ->
            (match call (Pident spawn) body with
             | [worker] when matches work worker -> ()
             | _ -> fail body.exp_loc "expected spawn of worker")
        | _ -> fail fn.exp_loc "expected domain creation")
   | _ -> fail fork.exp_loc "expected count - 1 workers");
  let main,join = sequence rest in
  unit_call work main;
  match call (path ["List";"iter"]) join with
  | [fn;workers] when refers (path ["Domain";"join"]) fn && matches handles workers ->
      fork.exp_loc,join.exp_loc
  | _ -> fail join.exp_loc "expected join of every worker before publication"

let alternative name c =
  match c.c_lhs.pat_desc,c.c_guard,c.c_cont with
  | Tpat_value p,None,None ->
      (match (p :> pattern).pat_desc with
       | Tpat_construct (_,d,_,args,None) when d.cstr_name = name &&
            Path.same (Data_types.cstr_res_type_path d) Predef.path_option -> args
       | _ -> fail c.c_lhs.pat_loc "expected option pattern %s" name)
  | _ -> fail c.c_lhs.pat_loc "unexpected dispatch case"

let dispatch pool count work e =
  match e.exp_desc with
  | Texp_match (arg,_,[some;none],[],Total) when matches pool arg ->
      (match alternative "Some" some,alternative "None" none with
       | [_,fn],[] ->
           (match call (Pident (binder fn)) some.c_rhs with
            | [amount;worker] when extra count amount && matches work worker -> ()
            | _ -> fail some.c_rhs.exp_loc "unexpected dispatcher call")
       | _ -> fail e.exp_loc "unexpected pool arguments");
      fork_join count work none.c_rhs
  | _ -> fail e.exp_loc "expected dispatch before publication without escaped writable alias"

let inspect structure =
  let _,uid,impl = exported structure "init" in
  let range,_,_ = exported structure "range" in
  let chunks_fn,_,_ = exported structure "chunks" in
  let capacity,_,_ = exported structure "capacity" in
  let pool,jobs,grain,n,f,body = match function_body impl with
    | [Optional "pool",p;Labelled "jobs",j;Labelled "grain",g;Nolabel,n;Nolabel,f],body ->
        binder p,binder j,binder g,binder n,binder f,body
    | _ -> fail impl.exp_loc "unexpected init interface" in
  let guard,body = sequence body in
  (match guard.exp_desc with
   | Texp_ifthenelse (test,bad,None) when binary "<" (matches jobs) (integer 1) test ->
       (match call (path ["invalid_arg"]) bad with
        | [{exp_desc=Texp_constant (Const_string _);_}] -> ()
        | _ -> fail bad.exp_loc "expected invalid_arg")
   | _ -> fail guard.exp_loc "expected positive jobs guard");
  let chunks,call_chunks,body = binding Nonrecursive body in
  invocation chunks_fn grain [n] call_chunks;
  let count,limit,branch = binding Nonrecursive body in
  require limit (binary "min" (matches chunks)
    (binary "min" (matches jobs) (matches capacity)) limit) "unexpected participant count";
  let parallel = match branch.exp_desc with
    | Texp_ifthenelse (test,serial,Some parallel) when binary "<=" (matches count) (integer 1) test ->
        (match call (path ["Iarray";"init"]) serial with
         | [length;callback] when matches n length && matches f callback -> parallel
         | _ -> fail serial.exp_loc "unexpected sequential path")
    | _ -> fail branch.exp_loc "expected sequential path for count <= 1" in
  let cursor,init,body = binding Nonrecursive parallel in
  (match call (path ["Atomic";"make"]) init with
   | [zero] when integer 0 zero -> ()
   | _ -> fail init.exp_loc "expected private cursor at zero");
  let slots,allocation,body = binding Nonrecursive body in
  Slots.allocate n allocation;
  let work,fn,rest = binding Recursive body in
  let claim,loop = claim_loop range grain n chunks slots f cursor work fn in
  let run,gather = sequence rest in
  let fork,join = dispatch pool count work run in
  Slots.gather n slots gather;
  `Assoc ["uid",`String (Format.asprintf "%a" Shape.Uid.print uid);
          "allocate",span allocation.exp_loc;"claim",span claim;"fill",span loop;
          "fork",span fork;"join",span join;"gather",span gather.exp_loc]
