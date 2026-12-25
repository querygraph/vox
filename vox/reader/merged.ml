(* Functions that need each other, and that all call themselves.

   One loop, called [full_or_half] below, can do the work of all of them, with a number that says which one runs. With [full]
   and [half], this becomes the definition of [full], and [half] starts the same loop with 1:

     let full total items =
       let rec full_or_half which total items =
         let full total items = full_or_half 0 total items in
         let half total items = full_or_half 1 total items in
         match which with 0 -> ... | _ -> ...  (* What each did before. *)
       in full_or_half 0 total items

   Both have the very same loop, and [Lifted.once] reads it once. So a property can be about both.

   They have to take arguments of the same types and give the same type of answer. *)
open Typedtree
open Frontend
open Copies

type func = {
  binding : value_binding;
  id : Ident.t;
  arguments : pattern list;  (* With the one that it ends in cases of. *)
  answer : Types.type_expr;
}

let func binding =
  let id = name binding in
  let argument p = match p with
    | {fp_arg_label=Nolabel;fp_kind=Tparam_pat p;_} -> p
    | _ -> fail p.fp_loc "%s and another function need each other. Give them arguments without labels" (Ident.name id) in
  match binding.vb_expr.exp_desc with
  | Texp_function {params;body;_} ->
      let last,answer = match body with
        | Tfunction_body e -> [],e.exp_type
        | Tfunction_cases {fc_cases=c :: _;fc_ret_type;_} -> [c.c_lhs],fc_ret_type
        | Tfunction_cases _ -> fail binding.vb_loc "expected an exhaustive function" in
      {binding; id; arguments=List.map argument params @ last; answer}
  | _ -> fail binding.vb_loc "expected a function"

(* {1 Pieces of a typed tree}

   The compiler records more than Vox reads, such as modes and the places of values. Take that from
   a [binding] and from a call that is there already. *)

let bind binding id (p : pattern) =
  match binding.vb_pat.pat_desc with
  | Tpat_var v -> {p with pat_desc=Tpat_var {v with id; name=Location.mknoloc (Ident.name id)}; pat_extra=[]; pat_attributes=[]}
  | _ -> fail binding.vb_loc "expected a function with a name"

(* A call between two of the functions. *)
let example funcs =
  let found = ref None in
  let base = Tast_iterator.default_iterator in
  let expr self e =
    (match e.exp_desc with
    | Texp_apply ({exp_desc=Texp_ident {path=Pident id;_};_},_,_,_,_,_) when List.exists (fun f -> Ident.same f.id id) funcs -> found := Some e
    | _ -> ());
    base.expr self e in
  let i = {base with expr} in
  List.iter (fun f -> i.expr i f.binding.vb_expr) funcs;
  match !found with
  | Some e -> e
  | None -> fail (List.hd funcs).binding.vb_loc "expected a call with every argument"

let plain example loc ty exp_desc = {example with exp_desc; exp_loc=loc; exp_type=ty; exp_extra=[]; exp_attributes=[]}

let var example loc ty id =
  match example.exp_desc with
  | Texp_apply ({exp_desc=Texp_ident i;_},_,_,_,_,_) -> plain example loc ty (Texp_ident {i with path=Pident id})
  | _ -> assert false

let call example loc ty id args =
  match example.exp_desc with
  | Texp_apply (f,given,position,mode,yielding,zero) ->
      let sort = match given with (_,Arg (_,sort)) :: _ -> sort | _ -> fail loc "supply every argument here" in
      let f = var example loc f.exp_type id in
      plain example loc ty (Texp_apply (f,List.map (fun e -> Types.Nolabel,Arg (e,sort)) args,position,mode,yielding,zero))
  | _ -> assert false

(* {1 The loop} *)

let separate interface bindings =
  let funcs = List.map func bindings in
  let first = List.hd funcs in
  let loc = first.binding.vb_loc in
  let types f = f.answer :: List.map (fun (p : pattern) -> p.pat_type) f.arguments in
  let alike f = List.compare_lengths (types f) (types first) = 0 && Ctype.is_equal Env.empty false (types f) (types first) in
  (match List.find_opt (fun f -> not (alike f)) funcs with
  | Some f -> fail f.binding.vb_loc "%s and %s need each other, and both call themselves. Vox can check them if their arguments and answers have the same types"
                (Ident.name first.id) (Ident.name f.id)
  | None -> ());
  let param = match List.find_map (fun b -> match b.vb_expr.exp_desc with Texp_function {params=p :: _;_} -> Some p | _ -> None) bindings with
    | Some p -> p
    | None -> fail loc "name the argument of %s and use match, as in let rec %s x = match x with" (Ident.name first.id) (Ident.name first.id) in
  let example = example funcs in
  let bind = bind first.binding in
  let define ?(attributes=[]) b id e = {b with vb_pat=(match b.vb_pat.pat_desc with
    | Tpat_var v -> {b.vb_pat with pat_desc=Tpat_var {v with id}}
    | _ -> b.vb_pat); vb_expr=e; vb_attributes=attributes} in
  let body f params e = match f.binding.vb_expr.exp_desc with
    | Texp_function g -> {f.binding.vb_expr with exp_desc=Texp_function {g with params; body=Tfunction_body e}}
    | _ -> assert false in
  let number i = plain example loc Predef.type_int (Texp_constant (Const_int i)) in
  let fresh_arguments f = List.mapi (fun i (p : pattern) -> match p.pat_desc with
    | Tpat_var {id;_} -> p,Frontend.variable (Ident.name id)
    | _ -> p,Frontend.variable (Printf.sprintf "arg%d" (i + 1))) f.arguments in
  (* [f] with other names for its arguments, where [run] is the loop. *)
  let start f run which =
    let given = fresh_arguments f in
    let values = List.map (fun ((p : pattern),id) -> var example f.binding.vb_loc p.pat_type id) given in
    body f (List.map (fun (p,id) -> {param with fp_kind=Tparam_pat (bind id p)}) given)
      (call example f.binding.vb_loc f.answer run (number which :: values)) in
  let run,loop =
    let run = Frontend.variable (String.concat "_or_" (List.map (fun f -> Ident.name f.id) funcs)) and which = Frontend.variable "which" in
    let given = fresh_arguments first in
    let inner = List.map (fun f -> f.id,Frontend.variable (Ident.name f.id)) funcs in
    (* What [f] did before, with the arguments of the loop. *)
    let work f =
      let same (p : pattern) (_,id) = match p.pat_desc with Tpat_var v -> Some (v.id,id) | _ -> None in
      let e = copy (List.filter_map Fun.id (List.map2 same f.arguments given) @ inner) f.binding.vb_expr in
      let copied = func {f.binding with vb_expr=e} in
      let value (p : pattern) id = var example p.pat_loc p.pat_type id in
      let params,inside = match e.exp_desc with
        | Texp_function {params;body=Tfunction_body e;_} -> List.length params,e
        | Texp_function {params;body=Tfunction_cases c;_} ->
            let subject = List.nth copied.arguments (List.length params) and _,id = List.nth given (List.length params) in
            let case c = {c with c_lhs=as_computation_pattern c.c_lhs} in
            List.length params,plain example e.exp_loc f.answer (Texp_match (value subject id,param.fp_sort,List.map case c.fc_cases,[],c.fc_partial))
        | _ -> assert false in
      (* A simple argument has the name of the loop's. Take the others apart. *)
      let unpack i (p : pattern) inside = match p.pat_desc with
        | Tpat_var _ -> inside
        | _ when i >= params -> inside
        | _ -> plain example p.pat_loc f.answer (Texp_let (Nonrecursive,[{f.binding with vb_pat=p; vb_expr=value p (snd (List.nth given i)); vb_attributes=[]}],inside)) in
      List.fold_right2 unpack (List.init (List.length copied.arguments) Fun.id) copied.arguments inside in
    let branches =
      let pattern i = {(bind which (List.hd first.arguments)) with
        pat_desc=(if i = List.length funcs - 1 then Tpat_any else Tpat_constant (Const_int i)); pat_type=Predef.type_int} in
      List.mapi (fun i f -> {c_lhs=as_computation_pattern (pattern i); c_cont=None; c_guard=None; c_rhs=work f}) funcs in
    let choose = plain example loc first.answer (Texp_match (var example loc Predef.type_int which,param.fp_sort,branches,[],Total)) in
    let local (i,f) rest =
      let id = List.assq f.id inner in
      plain example loc first.answer (Texp_let (Nonrecursive,[define ~attributes:(rules interface f.binding) f.binding id (start f run i)],rest)) in
    let inside = List.fold_right local (List.mapi (fun i f -> i,f) funcs) choose in
    let which = {(bind which (List.hd first.arguments)) with pat_type=Predef.type_int} in
    let params = which :: List.map (fun (p,id) -> bind id p) given in
    run,define first.binding run (body first (List.map (fun p -> {param with fp_kind=Tparam_pat p}) params) inside) in
  let whole i f =
    let e = start f run i in
    match e.exp_desc with
    | Texp_function ({body=Tfunction_body inside;_} as g) ->
        {f.binding with vb_expr={e with exp_desc=Texp_function {g with body=Tfunction_body
          (plain example loc f.answer (Texp_let (Recursive,[loop],inside)))}}}
    | _ -> assert false in
  List.mapi whole funcs
