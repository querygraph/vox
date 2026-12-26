(* Read a whole, pure compilation unit without knowing any client names.
   Only assigned slots, declared functions and a short list of resolved
   primitives survive the compiler boundary. *)
open Typedtree
open Frontend
open Pure_context
open Pure_term

(* A function that only passes its own list to one of [List] is itself the recursive function that
   this stands for. Then its rules are about every part of the list as well. What it keeps next to the
   list has to be a parameter, and the callback can't use either, because they change on the way. *)
let through params e =
  let id e = match e.exp_desc with Texp_ident {path=Pident id;_} when e.exp_extra = [] -> Some id | _ -> None in
  let positional = List.for_all (function (Types.Nolabel,Arg _) -> true | _ -> false) in
  let call f args = if List.compare_length_with args (snd (Option.get (listed f))) = 0 then Some (f,args) else None in
  let direct = match e.exp_desc with
    | Texp_apply (f,args,_,_,_,_) when listed f <> None && positional args -> call f (given e.exp_loc args)
    | Texp_apply ({exp_desc=Texp_ident {path=p;_};_},[_,Arg (x,_);_,Arg (f,_)],_,_,_,_) when Path.same p (path ["|>"]) ->
        begin match f.exp_desc with
        | Texp_apply (f,args,_,_,_,_) when listed f <> None && positional args -> call f (given e.exp_loc args @ [x])
        | _ -> None
        end
    | _ -> None in
  let own id = List.exists (Ident.same id) params in
  let usable (f,args) =
    let name,_ = Option.get (listed f) in
    let parts = Lists.parts name args in
    match id parts.list,Option.map id parts.kept with
    | Some list,kept when Lists.direct name && own list && kept <> Some None ->
        let changing = list :: Option.to_list (Option.join kept) in
        let free = ref true in
        let look used = if List.exists (Ident.same used) changing then free := false in
        Option.iter (Focus.references look) parts.callback;
        if !free && (kept = None || not (Ident.same list (Option.get (Option.join kept)))) then Some (f,name,parts,changing) else None
    | _ -> None in
  Option.bind direct usable

(* An optional parameter with a default. The function gets an option, and the default is only
   evaluated without a value. *)
let default p = match p.fp_arg_label,p.fp_kind with
  | Optional name,Tparam_optional_default (pat,e,_) -> Some (name,pat,e)
  | _ -> None

(* Such a parameter as a pattern, with the step that gives it its value before the rest runs. *)
let filled ctx (name,pat,e) =
  let loc = pat.pat_loc in
  let ty = Data.read ctx.types loc pat.pat_type in
  let family = Data.option ty in
  Pure_expr.local ~ty:family (fun () -> reserve ctx) loc name (fun parameter given ->
    let case tag args body =
      let shape = node loc family "construct" ["family",`String "option"; "name",`String tag; "args",`List args] in
      `Assoc ["pattern",shape; "body",body] in
    let some = Pure_expr.local ~ty (fun () -> reserve ctx) loc "part" (fun part x -> case "Some" [part] x) in
    let value = node loc ty "match" ["subject",given; "cases",`List [case "None" [] (expression ctx e); some]] in
    let pat = pattern ctx pat in
    parameter,fun result body -> node loc result "let" ["pattern",pat; "value",value; "body",body])

(* What others can call. *)
let head binding =
  let loc = binding.vb_loc in
  let id,uid = match binding.vb_pat.pat_desc with
    | Tpat_var {id;uid;_} when binding.vb_pat.pat_extra = [] -> id,uid
    | _ -> fail loc "expected a named top-level function" in
  let name = Ident.name id in
  let impl = binding.vb_expr in
  annotations impl.exp_extra;
  let params,body = match impl.exp_desc with
    | Texp_function {params;body;_} -> params,body
    | _ -> fail loc "expected a function definition for %s, or a constant such as 100" name in
  let uid = Format.asprintf "%a" Shape.Uid.print uid in
  {name; id; uid; arity=Typedtree.function_arity params body; order=Orders.read impl},params,body

(* [functions] are those before this one, and [group] has it with all that are defined together. *)
let definition lifted wraps providers families functions flag group binding =
  let loc = binding.vb_loc in
  let fn,params,body = head binding in
  let {name;uid;_} = fn in
  let recursive = flag = Asttypes.Recursive in
  let types = Data.scope ~providers families in
  let rules =
    let rule key = Markers.rule key binding.vb_attributes in
    let named p = match argument ~top:true p with
      | {pat_desc=Tpat_var {id;_};pat_type;_} -> Some (id,pat_type)
      | _ -> None in
    let givens = if List.exists (fun p -> default p <> None) params then [] else List.filter_map named params in
    if List.compare_lengths givens params <> 0 then None
    else Some {keeps=rule "vox.invariant"; accepts=rule "vox.requires"; answers=rule "vox.ensures"; givens; used=None} in
  let facts = match rules with
    | Some {accepts=Some (name,_ as accepts);givens;_} when List.exists (fun fn -> fn.name = name && List.compare_length_with givens fn.arity = 0) functions ->
        [Lifted.named loc accepts givens]
    | _ -> [] in
  let ctx = {types; providers; cell=None; wraps; slots=[]; next_slot=0; tests=None; locals=[]; copies=0; owner=name; enclosing=None; captured=[]; lifted; rules; cells=[]; constants=[]; facts;
             final=(match body with Tfunction_body e -> Statements.final e | Tfunction_cases _ -> []);
             functions=(if recursive then group @ functions else functions)} in
  let labels,optional = Parallel_call.labels (List.map (fun p -> p.fp_arg_label) params) in
  let given = List.map (fun p -> match default p with Some d -> Either.Right d | None -> Left (argument ~top:true p)) params in
  let rest,result = match body with
    | Tfunction_body e -> [],e.exp_type
    | Tfunction_cases {fc_partial=Total;fc_cases=c::_;fc_ret_type;fc_exp_extra;_} ->
        annotations (List.map (fun extra -> extra,loc,[]) fc_exp_extra);
        [c.c_lhs],fc_ret_type
    | Tfunction_cases _ -> fail loc "expected an exhaustive function" in
  let input (p : Typedtree.pattern) = Data.parameter types p.pat_loc p.pat_type in
  let inputs = List.map (Either.fold ~left:input ~right:(fun (_,p,_) -> Data.option (input p))) given @ List.map input rest in
  let output = Data.signature types loc result in
  let read_parameter = Either.fold ~left:(fun p -> pattern ctx p,None) ~right:(fun d -> let p,fill = filled ctx d in p,Some fill) in
  let patterns,fills = List.split (List.map read_parameter given) in
  let fills = List.filter_map Fun.id fills in
  let marked names = List.exists (fun (a : Parsetree.attribute) -> List.mem a.attr_name.txt names) binding.vb_attributes in
  (* Without a rule there is nothing to prove by induction. A precondition may only hold for the
     whole list. *)
  let inductive = marked ["vox.ensures"; "vox.check"] && not (marked ["vox.requires"; "vox.invariant"]) in
  let simple = List.filter_map (function
    | Either.Left {pat_desc=Tpat_var {id;_};_} -> Some id
    | _ -> None) given in
  let through = match body with
    | Tfunction_body e when inductive && not recursive && labels = [] && List.compare_lengths simple given = 0 ->
        Option.map (fun found -> e,found) (through simple e)
    | _ -> None in
  let recursive = recursive || through <> None in
  let patterns,code = match body with
    | Tfunction_body _ when through <> None ->
        let e,(f,name,parts,changing) = Option.get through in
        let types_of = Lists.parts name (fst (arrows f.exp_type)) in
        let read = expression ctx in
        let list = Data.read types loc types_of.list in
        let again kept rest =
          let next = List.combine changing (rest :: Option.to_list kept) in
          let argument id = match List.find_opt (fun (other,_) -> Ident.same id other) next with
            | Some (_,x) -> x
            | None ->
                let given = List.combine simple inputs in
                node loc (snd (List.find (fun (other,_) -> Ident.same id other) given)) "var" ["slot",`Int (Option.get (lookup_slot ctx id))] in
          node loc output "call" ["name",`String fn.name; "args",`List (List.map argument simple); "uid",`String fn.uid] in
        let source = {Lists.callback=Option.map (fun f -> Source f) parts.callback; kept=None; list=Source parts.list} in
        patterns,["body",list_body ctx e.exp_loc name source types_of ~again ~list ~output
                    ~kept:(Option.map read parts.kept) (read parts.list)]
    | Tfunction_cases {fc_cases;_} when fills = [] && List.exists (fun c -> Constant_match.tested c.c_lhs) fc_cases ->
        let subject = List.hd rest in
        let ty = Data.read types loc subject.pat_type in
        Pure_expr.local ~ty (fun () -> reserve ctx) loc "arg" (fun pat x ->
          patterns @ [pat], ["body",chain ctx loc ty output x (List.map plain fc_cases)])
    | _ -> patterns, match body with
    | Tfunction_body e ->
        let scope i index cell =
          let inner = {ctx with slots=(i,index) :: ctx.slots; cell} in
          expression inner,pattern inner in
        let reserve () = reserve ctx in
        let read = expression ctx in
        let body = match Counter.allocation e with
          | Some init ->
              (* A plain loop over an array has rules of its own. *)
              (match attempt ctx (fun () -> Counter.capture ~reserve ~annotations ~read ~scope e init) with
               | Some body -> body
               | None -> read e)
          | None ->
              match Fill.allocation e with
              | Some init -> Fill.capture ~reserve ~annotations ~read ~scope ~output e init
              | None -> read e in
        ["body",List.fold_right (fun fill body -> fill output body) fills body]
    | Tfunction_cases _ when fills <> [] -> fail loc "use fun and match in a function with a default"
    | Tfunction_cases {fc_cases;_} ->
        ["cases",`List (List.concat_map (branch ctx) fc_cases)] in
  let requests = Markers.request ~interface:false binding.vb_attributes in
  let kept = Option.fold ~none:false ~some:(fun v -> v.used <> None) rules in
  let requests = List.filter (fun (key,_) -> not (kept && key = "invariant")) requests in
  `Assoc (["kind",`String "function"; "name",`String name;
               "uid",`String uid;
               "span",span loc; "recursive",`Bool recursive;
               "arity",`Int (Data.arity types); "inputs",`List inputs; "output",output;
               "params",`List patterns] @ labels @ optional @ requests @ code)

let inspect ?helped ~providers ~request ~interface source structure =
  let items,(selected,omitted),coverage,keep = Focus.select ?helped ~request ~interface structure.str_items in
  let attributes = List.concat_map (fun item -> match item.str_desc with
    | Tstr_value (_,bindings) -> List.concat_map (fun b -> b.vb_attributes) bindings
    | _ -> []) items in
  let wraps = ref [] in
  let name item = match item.str_desc with
    | Tstr_value (_,bindings) -> List.concat_map (fun b -> List.map Ident.name (pat_bound_idents b.vb_pat)) bindings
    | _ -> [] in
  let lifted = {codes=[]; known=[]; taken=List.concat_map name structure.str_items; made=[]; outsides=[]; own=[]} in
  let rec read families functions = function
    | [] -> []
    | item :: rest ->
        match item.str_desc with
        | Tstr_type (_,ds) ->
            let families,codes = Data.declarations ~providers families ds in
            codes @ read families functions rest
        | Tstr_exception _ -> read families functions rest
        | Tstr_open {open_expr;_} when Data.opens providers open_expr -> read families functions rest
        | Tstr_value (flag,bindings) ->
            let group = List.map (fun b -> let fn,_,_ = head b in fn) bindings in
            let define binding =
              let code = definition lifted wraps providers families functions flag group binding in
              let inside = List.rev lifted.codes in
              lifted.codes <- [];
              inside @ [code] in
            let codes = List.concat_map define bindings in
            codes @ read families (group @ functions) rest
        | _ -> fail item.str_loc "expected a type or a function" in
  let declarations = read Data.builtins [] items in
  if declarations = [] then failwith "expected at least one type or function";
  Markers.check ~omitted ~interface:false source (selected @ attributes @ !wraps);
  ("declarations",`List declarations) :: coverage,keep
