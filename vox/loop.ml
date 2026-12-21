(* A fresh allocation, a complete forward loop and the final read or
   publication. The two clients decide which terminal writes are legal. *)
open Typedtree
open Frontend
open Pure_expr

let allocation fn e =
  match e.exp_desc with
  | Texp_let (Nonrecursive,[{vb_pat=pat;vb_expr=create;_}],rest) ->
      (match call fn create,pat.pat_desc with
       | (_::_ as args),Tpat_var {id;uid;_} ->
           Some (id,Format.asprintf "%a" Shape.Uid.print uid,create,args,rest)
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

let parts annotations e create rest =
  List.iter (fun x -> annotations x.exp_extra) [e;create;rest];
  match rest.exp_desc with
  | Texp_sequence (loop,_,result) ->
      annotations result.exp_extra;
      let i,limit,body = range annotations loop in
      loop,result,i,limit,body
  | _ -> fail rest.exp_loc "follow the private allocation with a loop and the final result"

let bind loop id slot =
  int loop.exp_loc "bind" ["name",`String (Ident.name id); "slot",`Int slot]

let locations create loop writes result =
  `Assoc ["create",span create.exp_loc; "loop",span loop.exp_loc;
          "writes",writes; "return",span result.exp_loc]

(* A branch computes one value or leaves the reference unchanged. The
   buffer client disallows skipped writes. No effect can follow a store. *)
let visit ~annotations ~pattern ~read ~ty ~skip ~write body =
  let writes = ref [] in
  let rec update e =
    let loc = e.exp_loc in
    annotations e.exp_extra;
    let node = node loc ty in
    match e.exp_desc with
    | Texp_ifthenelse (test,yes,no) ->
        let test = read test in
        let yes = update yes in
        let no = match no with None -> skip loc | Some no -> update no in
        node "if" ["args",`List [test;yes;no]]
    | Texp_let (Nonrecursive,[{vb_pat=pat;vb_expr=value;_}],next) ->
        let value = read value in
        let pat = pattern pat in
        node "let" ["pattern",pat; "value",value; "body",update next]
    | Texp_sequence (({exp_desc=Texp_assert (test,_);_} as check),_,next) ->
        annotations check.exp_extra;
        let test = read test in
        node "assert" ["check",span check.exp_loc; "args",`List [test;update next]]
    | Texp_construct (_,d,_,[],_) when d.cstr_name = "()" -> skip loc
    | _ ->
        writes := span loc :: !writes;
        write e in
  let result = update body in
  result,`List (List.rev !writes)
