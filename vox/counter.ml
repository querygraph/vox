(* A fresh, nonescaping integer reference is the entire private state.
   Each branch either leaves it alone or assigns exactly once at its
   end. Pure reads of !cell refer to its value on entry to this visit. *)
open Typedtree
open Frontend
open Pure_expr

let deref = path ["!"]

let read_cell loc cell arg =
  match cell with
  | Some (id,slot) when matches id arg -> int loc "var" ["slot",`Int slot]
  | _ -> fail loc "read only the private counter"

let allocation e =
  match e.exp_desc with
  | Texp_let (Nonrecursive,[{vb_pat=pat;vb_expr=create;_}],rest) ->
      (match call (path ["ref"]) create,pat.pat_desc with
       | [seed],Tpat_var {id;uid;_} -> Some (id,uid,create,seed,rest)
       | _ -> None)
  | _ -> None

let bound annotations e =
  annotations e.exp_extra;
  match call (path ["-"]) e with
  | [length;one] when Frontend.integer 1 one -> length
  | _ -> fail e.exp_loc "use Iarray.length input - 1 as the upper bound"

let range annotations e =
  annotations e.exp_extra;
  match e.exp_desc with
  | Texp_for {for_id;for_dir=Upto;for_from;for_to;for_body;_}
    when Frontend.integer 0 for_from ->
      for_id,bound annotations for_to,for_body
  | _ -> fail e.exp_loc "use a forward loop from 0 to Iarray.length input - 1"

let transition ~annotations ~pattern ~read cell previous body =
  let writes = ref [] in
  let rec update e =
    let loc = e.exp_loc in
    annotations e.exp_extra;
    let store dest rhs =
      if not (matches cell dest) then fail dest.exp_loc "write only the private counter";
      writes := span loc :: !writes;
      rhs in
    let change dest op =
      store dest (int loc "primitive" ["name",`String op;
          "args",`List [previous; int loc "integer" ["value",`Int 1]]]) in
    match e.exp_desc with
    | Texp_ifthenelse (test,yes,no) ->
        let test = read test in
        let yes = update yes in
        let no = match no with None -> previous | Some no -> update no in
        int loc "if" ["args",`List [test;yes;no]]
    | Texp_let (Nonrecursive,[{vb_pat=pat;vb_expr=value;_}],next) ->
        let value = read value in
        let pat = pattern pat in
        int loc "let" ["pattern",pat; "value",value; "body",update next]
    | Texp_sequence (({exp_desc=Texp_assert (test,_);_} as check),_,next) ->
        annotations check.exp_extra;
        let test = read test in
        int loc "assert" ["check",span check.exp_loc; "args",`List [test;update next]]
    | Texp_construct (_,d,_,[],_) when d.cstr_name = "()" -> previous
    | _ ->
        (match call (path [":="]) e,call (path ["incr"]) e,call (path ["decr"]) e with
         | [dest;rhs],_,_ -> store dest (read rhs)
         | _,[dest],_ -> change dest "+"
         | _,_,[dest] -> change dest "-"
         | _ -> fail loc "end each branch with one assignment, incr, decr or ()") in
  let result = update body in
  result,`List (List.rev !writes)

let capture ~reserve ~annotations ~read ~scope e (cell,uid,create,initial,rest) =
  List.iter (fun x -> annotations x.exp_extra) [e;create;rest];
  if not (Pure_types.integer initial.exp_type) then
    fail create.exp_loc "use a fresh int ref for the running value";
  let seed = read initial in
  let loop,result = match rest.exp_desc with
    | Texp_sequence (loop,_,result) -> loop,result
    | _ -> fail rest.exp_loc "follow the private allocation with a loop and its final read" in
  annotations result.exp_extra;
  (match call deref result with
   | [arg] when matches cell arg -> ()
   | _ -> fail result.exp_loc "return the final value of the private counter");
  let i,limit,body = range annotations loop in
  let length = read limit in
  let index = reserve () in
  let accumulator = reserve () in
  let read,pattern = scope i index cell accumulator in
  let old = int create.exp_loc "var" ["slot",`Int accumulator] in
  let step,writes = transition ~annotations ~pattern ~read cell old body in
  let bind id slot = int loop.exp_loc "bind" ["name",`String (Ident.name id); "slot",`Int slot] in
  let uid = Format.asprintf "%a" Shape.Uid.print uid in
  int e.exp_loc "fold"
    ["operation",`String "for"; "uid",`String uid;
     "length",length; "index",bind i index; "accumulator",bind cell accumulator;
     "seed",seed; "body",step; "cell",`Assoc
       ["create",span create.exp_loc; "loop",span loop.exp_loc;
        "writes",writes; "return",span result.exp_loc]]
