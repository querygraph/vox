(* Read a whole, pure compilation unit without knowing any client names.
   Only assigned slots, declared functions and a short list of resolved
   primitives survive the compiler boundary. *)
open Typedtree
open Frontend
module Data = Pure_types

type fn = { id : Ident.t; name : string; arity : int }
type context = {
  types : Data.scope;
  functions : fn list;
  mutable slots : Ident.t list;
}

(* An unrecognized annotation must not turn a request for a proof
   into an unchecked function, even if another claim succeeds. *)
let vox a =
  a.Parsetree.attr_name.txt = "vox" ||
  String.starts_with ~prefix:"vox." a.attr_name.txt

let annotation binding =
  match List.filter vox binding.vb_attributes with
  | [] -> `Null
  | [{attr_name={txt="vox.check";_};attr_payload=PStr [];attr_loc;_}] -> span attr_loc
  | a::_ -> fail a.attr_loc "expected one [@@vox.check] without a payload"

let check_annotations source structure =
  (* Some attributes on local bindings do not survive in the typed
     traversal. Match their source positions against the top-level
     typed bindings before deriving a single obligation. No term or
     type comes from this extra, syntactic pass. *)
  let key a =
    let loc = a.Parsetree.attr_loc in
    loc.loc_start.pos_cnum,loc.loc_end.pos_cnum,a.attr_name.txt in
  let allowed = List.concat_map (fun item -> match item.str_desc with
    | Tstr_value (_,[binding]) -> List.filter vox binding.vb_attributes
    | _ -> []) structure.str_items in
  let expected = List.map key allowed in
  let found = ref [] in
  let base = Ast_iterator.default_iterator in
  let attribute self a =
    if vox a then begin
      if not (List.mem (key a) expected) then
        fail a.attr_loc "put [@@vox.check] on a top-level function binding";
      found := key a :: !found
    end;
    base.attribute self a in
  let iter = {base with attribute} in
  let buffer = Lexing.from_string (In_channel.with_open_bin source In_channel.input_all) in
  Location.init buffer source;
  iter.structure iter (Parse.implementation buffer);
  if List.sort compare expected <> List.sort compare !found then
    failwith "Vox attributes disagree with the typed module"

let node loc ty op fields : Yojson.Safe.t =
  `Assoc (["op",`String op; "type",ty; "span",span loc] @ fields)

let annotations extras =
  List.iter (function
    | (Texp_constraint _ | Texp_inspected_type _),_,_ -> ()
    | _,loc,_ -> fail loc "unsupported annotation on pure expression") extras

let rec pattern ctx (p : pattern) =
  List.iter (function
    | (Tpat_constraint _ | Tpat_inspected_type _),_,_ -> ()
    | _,loc,_ -> fail loc "unsupported pattern annotation") p.pat_extra;
  let loc = p.pat_loc in
  let item = node loc (Data.read ctx.types loc p.pat_type) in
  let read = pattern ctx in
  match p.pat_desc with
  | Tpat_any -> item "any" []
  | Tpat_var {id;_} ->
      let index = List.length ctx.slots in
      ctx.slots <- ctx.slots @ [id];
      item "bind" ["slot",`Int index; "name",`String (Ident.name id)]
  | Tpat_tuple xs ->
      item "tuple" ["args",`List (List.map read (Protocol.unlabelled loc xs))]
  | Tpat_construct (_,desc,_,args,None) ->
      let fields = List.map (fun (_,p) -> read p) args in
      item "construct" (Data.constructor ctx.types.families loc desc fields)
  | _ -> fail loc "expected a variable, wildcard, product or constructor pattern"

let callee ctx loc path count =
  let arity name expected =
    if count <> expected then fail loc "expected %d arguments to %s" expected name in
  match List.find_opt (fun fn -> Path.same path (Path.Pident fn.id)) ctx.functions with
  | Some fn -> arity fn.name fn.arity; "call",fn.name
  | None ->
      let known = ["not",1; "&&",2; "||",2; "=",2] in
      match List.find_opt (fun (name,_) -> Path.same path (Frontend.path [name])) known with
      | Some (name,n) -> arity name n; "primitive",name
      | None -> fail loc "unsupported callee %s in a pure module" (Path.name path)

let rec expression ctx e =
  annotations e.exp_extra;
  let loc = e.exp_loc in
  let item = node loc (Data.read ctx.types loc e.exp_type) in
  let read = expression ctx in
  match e.exp_desc with
  | Texp_ident {path=Pident id;_} ->
      begin match List.find_index (Ident.same id) ctx.slots with
      | Some i -> item "var" ["slot",`Int i]
      | None -> fail loc "unbound value %s" (Ident.name id)
      end
  | Texp_construct (_,desc,_,args,_) ->
      let fields = List.map (fun (_,arg) -> read arg) args in
      item "construct" (Data.constructor ctx.types.families loc desc fields)
  | Texp_tuple (xs,_) ->
      item "tuple" ["args",`List (List.map read (Protocol.unlabelled loc xs))]
  | Texp_apply ({exp_desc=Texp_ident {path;_};exp_extra;exp_loc;_},args,_,_,_,_) ->
      annotations exp_extra;
      let op,name = callee ctx exp_loc path (List.length args) in
      let arg = function
        | Types.Nolabel,Arg (a,_) -> read a
        | _ -> fail loc "expected a full positional application" in
      let extra = match op,name,args with
        | "primitive","=",(_,Arg (a,_))::_ ->
            ["family",`String (Data.enumeration ctx.types loc a.exp_type)]
        | _ -> [] in
      item op (["name",`String name; "args",`List (List.map arg args)] @ extra)
  | Texp_ifthenelse (test,yes,Some no) ->
      item "if" ["args",`List (List.map read [test;yes;no])]
  | Texp_let (Nonrecursive,[{vb_pat=p;vb_expr=value;_}],body) ->
      let value = read value in
      let pat = pattern ctx p in
      begin match p.pat_desc with
      | Tpat_var _ | Tpat_any ->
          item "let" ["pattern",pat; "value",value; "body",read body]
      | _ -> fail p.pat_loc "use an exhaustive match to unpack a local value"
      end
  | Texp_match (arg,_,cases,[],Total) ->
      let branch c =
        match c.c_lhs.pat_desc,c.c_guard,c.c_cont with
        | Tpat_value p,None,None -> clause ctx (p :> pattern) c.c_rhs
        | _ -> fail c.c_lhs.pat_loc "guards and effects are outside the pure fragment" in
      let subject = read arg in
      item "match" ["subject",subject; "cases",`List (List.map branch cases)]
  | Texp_match _ -> fail loc "expected an exhaustive match without effects"
  | _ -> fail loc "unsupported expression in a pure module"

and clause ctx p rhs =
  let pat = pattern ctx p in
  `Assoc ["pattern",pat; "body",expression ctx rhs]

let definition families functions flag binding =
  let loc = binding.vb_loc in
  let id,uid = match binding.vb_pat.pat_desc with
    | Tpat_var {id;uid;_} when binding.vb_pat.pat_extra = [] -> id,uid
    | _ -> fail loc "expected a named top-level function" in
  let name = Ident.name id in
  let recursive = flag = Asttypes.Recursive in
  let impl = binding.vb_expr in
  annotations impl.exp_extra;
  let params,body = match impl.exp_desc with
    | Texp_function {params;body;_} -> params,body
    | _ -> fail loc "expected a function definition for %s" name in
  let fn = {name; id; arity=Typedtree.function_arity params body} in
  let types = Data.scope families in
  let ctx = {types; functions=(if recursive then fn :: functions else functions); slots=[]} in
  let param p = match p.fp_arg_label,p.fp_kind,p.fp_partial with
    | Types.Nolabel,Tparam_pat pat,Total -> pat
    | _ -> fail p.fp_loc "expected a total, positional function parameter" in
  let pats = List.map param params in
  let rest,result = match body with
    | Tfunction_body e -> [],e.exp_type
    | Tfunction_cases {fc_partial=Total;fc_cases=c::_;fc_ret_type;fc_exp_extra;_} ->
        annotations (List.map (fun extra -> extra,loc,[]) fc_exp_extra);
        [c.c_lhs],fc_ret_type
    | Tfunction_cases _ -> fail loc "expected an exhaustive function" in
  let inputs = List.map (fun p -> Data.signature types p.pat_loc p.pat_type) (pats @ rest) in
  let output = Data.signature types loc result in
  let patterns = List.map (pattern ctx) pats in
  let code = match body with
    | Tfunction_body e -> ["body",expression ctx e]
    | Tfunction_cases {fc_cases;_} ->
        let branch c =
          if c.c_guard <> None || c.c_cont <> None then fail c.c_lhs.pat_loc "expected a plain case";
          clause ctx c.c_lhs c.c_rhs in
        ["cases",`List (List.map branch fc_cases)] in
  fn, `Assoc (["kind",`String "function"; "name",`String name;
               "uid",`String (Format.asprintf "%a" Shape.Uid.print uid);
               "span",span loc; "recursive",`Bool recursive; "check",annotation binding;
               "arity",`Int (Data.arity types); "inputs",`List inputs; "output",output;
               "params",`List patterns] @ code)

let inspect source structure =
  check_annotations source structure;
  let rec read families functions = function
    | [] -> if functions = [] then failwith "expected at least one function" else []
    | item :: rest ->
        match item.str_desc with
        | Tstr_type (_,[d]) ->
            let f,code = Data.declaration families d in
            code :: read (f :: families) functions rest
        | Tstr_value (flag,[binding]) ->
            let fn,code = definition families functions flag binding in
            code :: read families (fn :: functions) rest
        | _ -> fail item.str_loc "expected one variant or function per declaration" in
  `List (read Data.builtins [] structure.str_items)
