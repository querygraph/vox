(* Closed patterns for the small control-flow fragments we translate.
   Strings on local variables are roles in a rule. The source may rename
   them freely. All uses compare compiler identities. A match consumes
   every expression, including handlers and all branches. *)
open Typedtree
open Frontend

type context = {
  locals : (string * Ident.t) list;
  record : string -> Location.t -> unit;
}

type rule = context -> expression -> unit
type pat = context -> pattern -> context

let explain what rule ctx e =
  try rule ctx e with Failure msg -> failwith (msg ^ " (" ^ what ^ ")")

let event name rule ctx e =
  ctx.record name e.exp_loc;
  explain name rule ctx e

let choice choices ctx e =
  let rec find = function
    | [] -> fail e.exp_loc "unrecognized operand"
    | (name,rule) :: next ->
        match rule ctx e with
        | () -> ctx.record name e.exp_loc
        | exception Failure _ -> find next
  in find choices

let check ?(locals=[]) uid (rule : rule) expr =
  let events = ref [] in
  let record name loc =
    events := `Assoc ["op",`String name;"span",span loc] :: !events in
  (* Reject casts and abstract types before looking through a node. The
     compiler itself inserts inspection annotations for constructors. *)
  let base = Tast_iterator.default_iterator in
  let visit self e =
    List.iter (function
      | (Texp_constraint _ | Texp_inspected_type _),_,_ -> ()
      | _,loc,_ -> fail loc "unsupported expression annotation in protocol") e.exp_extra;
    base.expr self e in
  let iter = {base with expr=visit} in
  iter.expr iter expr;
  rule {locals;record} expr;
  `Assoc ["uid",`String (Format.asprintf "%a" Shape.Uid.print uid);
          "span",span expr.exp_loc;"events",`List (List.rev !events)]

let introduce name id ctx = {ctx with locals=(name,id) :: ctx.locals}
let bind name ctx p =
  List.iter (function
    | (Tpat_constraint _ | Tpat_inspected_type _),_,_ -> ()
    | _,loc,_ -> fail loc "unsupported pattern annotation") p.pat_extra;
  match p.pat_desc with
  | Tpat_var {id;_} -> introduce name id ctx
  | _ -> fail p.pat_loc "expected binding for %s" name

let any ctx p = match p.pat_desc with
  | Tpat_any -> ctx
  | _ -> fail p.pat_loc "expected wildcard"

let parts loc patterns values =
  if List.compare_lengths patterns values <> 0 then fail loc "unexpected arity"

let pattern_list loc pats values ctx =
  parts loc pats values;
  List.fold_left2 (fun acc f arg -> f acc arg) ctx pats values

let unlabelled loc = List.map (function
  | None,x -> x
  | _ -> fail loc "unexpected tuple label")

let tuple_pat pats ctx p =
  match p.pat_desc with
  | Tpat_tuple xs -> pattern_list p.pat_loc pats (unlabelled p.pat_loc xs) ctx
  | _ -> fail p.pat_loc "expected tuple pattern"

let unboxed_pat pats ctx p =
  match p.pat_desc with
  | Tpat_unboxed_tuple xs ->
      let plain = List.map (function
        | None,x,_ -> x
        | _ -> fail p.pat_loc "unexpected unboxed tuple label") xs in
      pattern_list p.pat_loc pats plain ctx
  | _ -> fail p.pat_loc "expected unboxed tuple pattern"

let is_constructor ty name d =
  d.Data_types.cstr_name = name && Path.same (Data_types.cstr_res_type_path d) ty

let pat_ctor ty name pats ctx p =
  match p.pat_desc with
  | Tpat_construct (_,d,_,args,None) when is_constructor ty name d ->
      pattern_list p.pat_loc pats (List.map snd args) ctx
  | _ -> fail p.pat_loc "expected pattern %s" name

let unit_pat : pat = pat_ctor Predef.path_unit "()" []

let var name ctx e =
  match List.assoc_opt name ctx.locals with
  | Some id when matches id e -> ()
  | Some _ -> fail e.exp_loc "expected reference to %s" name
  | None -> invalid_arg ("unbound protocol role " ^ name)

let global p _ e =
  if not (refers p e) then fail e.exp_loc "expected resolved %s" (Path.name p)

let std name = global (path (String.split_on_char '.' name))
let int n _ e = if not (integer n e) then fail e.exp_loc "expected integer %d" n
let string _ e = match e.exp_desc with
  | Texp_constant (Const_string _) -> ()
  | _ -> fail e.exp_loc "expected literal string"

let expressions ctx loc rules values =
  parts loc rules values;
  List.iter2 (fun f x -> f ctx x) rules values

let tuple rules ctx e = match e.exp_desc with
  | Texp_tuple (xs,_) -> expressions ctx e.exp_loc rules (unlabelled e.exp_loc xs)
  | _ -> fail e.exp_loc "expected tuple"

let ctor ty name rules ctx e = match e.exp_desc with
  | Texp_construct (_,d,_,xs,_) when is_constructor ty name d ->
      expressions ctx e.exp_loc rules (List.map snd xs)
  | _ -> fail e.exp_loc "expected constructor %s" name

let unit : rule = ctor Predef.path_unit "()" []
let bool b = ctor Predef.path_bool (string_of_bool b) []
let none : rule = ctor Predef.path_option "None" []
let some r = ctor Predef.path_option "Some" [r]

let labelled f rules ctx e = match e.exp_desc with
  | Texp_apply (fn,args,_,_,_,None) ->
      f ctx fn;
      parts e.exp_loc rules args;
      List.iter2 (fun (label,rule) -> function
        | actual,Arg (arg,_) when actual = label ->
            (* An omitted optional argument can be a compiler-generated
               None with no source position. Point to the call itself. *)
            let located =
              if arg.exp_loc.loc_start.pos_lnum > 0 then arg
              else {arg with exp_loc=e.exp_loc} in
            rule ctx located
        | _ -> fail e.exp_loc "unexpected or omitted argument") rules args
  | _ -> fail e.exp_loc "expected direct application"

let plain r = Nolabel,r
let named name r = Labelled name,r
let app f args = labelled f (List.map plain args)
let call name args = app (std name) args
let invoke name args = app (var name) args
let get name = call "!" [var name]
let set name value = call ":=" [var name;value]

let labelled_fn patterns body ctx e =
  let params,result = function_body e in
  let pat (l,p) acc (label,actual) =
    if l <> label then fail actual.pat_loc "unexpected parameter label";
    p acc actual in
  parts e.exp_loc patterns params;
  body (List.fold_left2 (fun acc p arg -> pat p acc arg) ctx patterns params) result

let fn pats = labelled_fn (List.map plain pats)
let thunk body = fn [unit_pat] body

let binds ?(recursion=Asttypes.Nonrecursive) rules body ctx e =
  match e.exp_desc with
  | Texp_let (flag,bs,rest) when flag = recursion ->
      let env = pattern_list e.exp_loc (List.map fst rules) (List.map (fun b -> b.vb_pat) bs) ctx in
      let rhs = if flag = Recursive then env else ctx in
      List.iter2 (fun (_,f) b -> f rhs b.vb_expr) rules bs;
      body env rest
  | _ -> fail e.exp_loc "expected local binding"

let define name rhs = binds [bind name,rhs]
let recursive name rhs = binds ~recursion:Recursive [bind name,rhs]

let before first last ctx e =
  let a,b = sequence e in
  first ctx a;
  last ctx b

let rec seq = function
  | [] -> invalid_arg "empty protocol sequence"
  | [r] -> r
  | r::rest -> before r (seq rest)

let branch test yes no ctx e = match e.exp_desc,no with
  | Texp_ifthenelse (cond,t,alt),_ when Option.is_some alt = Option.is_some no ->
      test ctx cond;
      yes ctx t;
      Option.iter (fun rule -> rule ctx (Option.get alt)) no
  | _ -> fail e.exp_loc "unexpected conditional"

let guard test yes = branch test yes None
let while_ test body ctx e = match e.exp_desc with
  | Texp_while {wh_cond;wh_body;_} -> test ctx wh_cond; body ctx wh_body
  | _ -> fail e.exp_loc "expected while loop"

let for_ name first last body ctx e = match e.exp_desc with
  | Texp_for {for_id;for_dir=Upto;for_from;for_to;for_body;_} ->
      first ctx for_from;
      last ctx for_to;
      body (introduce name for_id ctx) for_body
  | _ -> fail e.exp_loc "expected ascending loop"

let cases subject rules ctx e = match e.exp_desc with
  | Texp_match (arg,_,cs,[],Total) ->
      subject ctx arg;
      parts e.exp_loc rules cs;
      List.iter2 (fun (pat,rhs) c ->
        match c.c_lhs.pat_desc,c.c_guard,c.c_cont with
        | Tpat_value p,None,None -> rhs (pat ctx (p :> pattern)) c.c_rhs
        | _ -> fail c.c_lhs.pat_loc "expected simple match case") rules cs
  | _ -> fail e.exp_loc "expected exhaustive match"

let catch body handler ctx e = match e.exp_desc with
  | Texp_try (main,[{c_lhs;c_rhs;c_guard=None;c_cont=None}],[]) ->
      body ctx main;
      handler (bind "exception" ctx c_lhs) c_rhs
  | _ -> fail e.exp_loc "expected catch-all handler"

let module_path unit_name name =
  let base = Path.Pident (Ident.create_persistent unit_name) in
  List.fold_left (fun p field -> Path.Pdot (p,field)) base (String.split_on_char '.' name)

let core_path = module_path "Leanox_core"
let core name = global (core_path name)

let init ~pool ~jobs ~grain ~length callback =
  labelled (core "Parallel.init")
    [Optional "pool",pool;named "jobs" jobs;named "grain" grain;plain length;plain callback]
