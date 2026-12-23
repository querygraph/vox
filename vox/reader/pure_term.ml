(* Read an expression of a pure function. Functions inside it are written out where they are used.
   Those that call themselves, and those of [List], become functions of their own. *)
open Typedtree
open Frontend
open Pure_context

let rec expression ctx e =
  annotations e.exp_extra;
  let loc = e.exp_loc in
  let ty = Data.read ~callback:true ctx.types loc e.exp_type in
  let item = node loc ty in
  let read = expression ctx in
  match e.exp_desc with
  | Texp_constant (Const_int n) -> item "integer" ["value",`Int n]
  | Texp_constant (Const_char c) -> item "integer" ["value",`Int (Char.code c)]
  | Texp_constant (Const_string (s,_,_)) ->
      if String.length s > 256 then fail loc "write a string of at most 256 bytes";
      item "text" ["codes",`List (List.map (fun c -> `Int (Char.code c)) (List.of_seq (String.to_seq s)))]
  | Texp_ident {path=p;_} when integer_constant p "min_int" -> item "min_int" []
  | Texp_ident {path=p;_} when integer_constant p "max_int" -> item "max_int" []
  | Texp_ident {path=p;_} when Path.same p (path ["not"]) -> item "negation" []
  | Texp_ident {path=(Pident id as p);_} ->
      begin match variable ctx e.exp_type p with
      | Some i -> item "var" ["slot",`Int i]
      | None ->
          match List.find_opt (fun fn -> Ident.same id fn.id) ctx.functions with
          | Some fn when fn.arity = 1 -> item "reference" ["name",`String fn.name; "uid",`String fn.uid]
          | _ -> fail loc "expected a local value or unary function %s" (Ident.name id)
      end
  | Texp_ident {path=Pdot (base,_) as p;_} when Data.library ctx.providers base ->
      fail loc "%s is not a number, a character, a Boolean or text. Export a function that returns it" (Path.name p)
  | Texp_function {params=[p];body=Tfunction_body e;_} ->
      let param = pattern ctx (argument p) in
      item "lambda" ["pattern",param; "body",read e]
  | Texp_function {params=[];body=Tfunction_cases {fc_cases;fc_partial=Total;fc_exp_extra;_};_} ->
      annotations (List.map (fun extra -> extra,loc,[]) fc_exp_extra);
      item "lambda_cases" ["cases",`List (List.concat_map (branch ctx) fc_cases)]
  | Texp_record {fields;extended_expression;_} ->
      let some_label = match fields.(0) with label,_,_ -> label in
      let f = Data.record_family ctx.types loc e.exp_type some_label in
      if Array.length fields <> List.length f.labels then fail loc "wrong field count";
      let base = match extended_expression with
        | None -> `Null
        | Some (b,_,_) ->
            let source = Data.record_family ctx.types loc b.exp_type some_label in
            if not (Path.same source.path f.path) then fail loc "changed record type";
            read b in
      let field i (label,_,definition) =
        if Data.label f loc label <> i then fail loc "unexpected field order";
        match definition with
        | Overridden (_,value) -> read value
        | Kept (_,Types.Immutable,_) when Option.is_some extended_expression -> `Null
        | _ -> fail loc "unsupported record field update" in
      let args = Array.to_list (Array.mapi field fields) in
      item "record" (["base",base; "args",`List args] @ Data.shape f)
  | Texp_field {record;label;_} ->
      let f = Data.record_family ctx.types loc record.exp_type label in
      let i = Data.label f loc label in
      item "field" (["base",read record; "index",`Int i; "label",`String label.lbl_name;
                     "uid",`String (Format.asprintf "%a" Shape.Uid.print label.lbl_uid)]
                    @ Data.shape f)
  | Texp_construct (_,desc,_,args,_) ->
      let fields = List.map (fun (_,arg) -> read arg) args in
      item "construct" (Data.constructor ctx.types loc desc fields)
  | Texp_tuple (xs,_) ->
      item "tuple" ["args",`List (List.map read (Protocol.unlabelled loc xs))]
  | Texp_apply ({exp_desc=Texp_ident {path=p;desc;_};exp_extra;_},args,_,_,_,None)
    when Path.same p Parallel_call.init ->
      annotations exp_extra;
      item "init" (Parallel_call.capture ~annotations ~pattern:(pattern ctx) ~read desc.val_uid e args)
  | Texp_apply ({exp_desc=Texp_ident {path=p;_};exp_extra;_},[Nolabel,Arg (arg,_)],_,_,_,None)
    when Path.same p Counter.deref ->
      annotations exp_extra;
      Counter.read_cell loc ctx.cell arg
  | Texp_apply ({exp_desc=Texp_ident {path=p;_};exp_extra;_},[Nolabel,Arg (msg,_)],_,_,_,None)
    when Path.same p (path ["invalid_arg"]) ->
      annotations exp_extra;
      item "invalid_arg" (Parallel_call.failure annotations loc msg)
  | Texp_apply ({exp_desc=Texp_ident {path=p;_};exp_extra;_},[Nolabel,Arg (what,_)],_,_,_,None)
    when List.exists (fun name -> Path.same p (path [name])) ["failwith";"raise";"raise_notrace"] ->
      (* Vox proves that nothing gets here, so what the exception carries doesn't matter. *)
      annotations exp_extra;
      let name = match Path.last p,what.exp_desc with
        | "failwith",_ -> "Failure"
        | _,Texp_construct (_,desc,_,_,_) -> desc.cstr_name
        | _ -> fail what.exp_loc "write the exception here, as in raise Not_found" in
      item "raise" ["name",`String name]
  | Texp_apply (f,args,_,_,_,_) when (match listed f with Some (_,n) -> n = List.length args | None -> false) ->
      annotations f.exp_extra;
      list_function ctx loc ty f (List.map (fun e -> Source e) (given loc args))
  | Texp_apply ({exp_desc=Texp_ident {path=Pident id;_};exp_extra;_},args,_,_,_,_) when inner ctx id <> None ->
      annotations exp_extra;
      let i = Option.get (inner ctx id) in
      if List.length args <> i.fn.arity then fail loc "expected %d arguments to %s" i.fn.arity (Ident.name id);
      call_inner ctx loc ty i (List.map read (given loc args))
  | Texp_apply ({exp_desc=Texp_ident {path=p;_};exp_extra;_},args,_,_,_,_) when choice p <> None ->
      annotations exp_extra;
      let unit_name,name = Option.get (choice p) in
      let type_of (a : Typedtree.expression) = Data.read ~callback:true ctx.types a.exp_loc a.exp_type in
      Choices.expand ~reserve:(fun () -> reserve ctx) ~type_of ~read ~apply:(apply ctx) loc ty unit_name name (given loc args)
  | Texp_apply ({exp_desc=Texp_ident {path=p;_};exp_extra;_},[_,Arg (x,_);_,Arg (f,_)],_,_,_,_) when Path.same p (path ["|>"]) ->
      annotations exp_extra;
      apply ctx f ty [read x]
  | Texp_apply ({exp_desc=Texp_ident {path=p;_};exp_extra;_},[_,Arg (f,_);_,Arg (x,_)],_,_,_,_) when Path.same p (path ["@@"]) ->
      annotations exp_extra;
      apply ctx f ty [read x]
  | Texp_apply ({exp_desc=Texp_ident {path=Pident id;_};exp_extra;_} as f,args,_,_,_,_) when List.exists (fun (other,_) -> Ident.same id other) ctx.locals ->
      annotations exp_extra;
      apply ctx f ty (List.map read (given loc args))
  | Texp_apply ({exp_desc=Texp_ident {path;desc;_};exp_extra;exp_loc;exp_type;_},args,_,_,_,_) ->
      annotations exp_extra;
      let op,name,origin = match variable ctx exp_type path with
        | Some slot when List.length args = 1 -> "apply",Path.name path,["slot",`Int slot]
        | Some _ -> fail exp_loc "a callback expects a single argument"
        | None -> callee ctx exp_loc path desc.val_uid (List.length args) in
      let arg = function
        | Types.Nolabel,Arg (a,_) -> read a
        | _ -> fail loc "expected a full positional application" in
      let extra = match op,name,args with
        | "primitive",("=" | "<>" | "<" | "<=" | ">" | ">="),(_,Arg (a,_))::_ ->
            if Data.ordered a.exp_type then ["family",`String "int"]
            else if name <> "=" && name <> "<>" then
              fail loc (match Types.get_desc a.exp_type with
                | Tvar _ -> "write the type of one of these values, as in (n : int), because this comparison accepts any"
                | _ -> "this comparison requires integers or characters")
            else (match name,Data.enumeration ctx.types a.exp_type with
                | "=",Some family -> ["family",`String family]
                (* The translation takes other values apart. *)
                | _ -> [])
        | ("primitive" | "integer_call"),_,_ -> Markers.wrap ctx.wraps name e.exp_attributes
        | _ -> origin in
      let fresh () = reserve ctx in
      let text = match op,name,args with
        | "primitive",("=" | "<>"),[_,Arg (a,_);_,Arg (b,_)] ->
            let constant e = match e.exp_desc with
              | Texp_constant (Const_string (s,_,_)) -> Some s | _ -> None in
            begin match constant a,constant b with
            | Some s,None -> Some (b,s) | None,Some s -> Some (a,s) | _ -> None end
        | _ -> None in
      begin match op with
      | _ when text <> None ->
          let subject,constant = Option.get text in
          if String.length constant > 64 then fail loc "compare with a constant of at most 64 bytes";
          let same = Pure_expr.same_text fresh loc (read subject) constant in
          if name = "=" then same else item "primitive" ["name",`String "not"; "args",`List [same]]
      | "call" | "import" when List.exists (fun (label,_) -> label <> Types.Nolabel) args ->
          (* Preserve the typechecker's parameter order and every label.
             Only a guarded call may pass through scheduler arguments. *)
          let labels,_ = Parallel_call.labels (List.map fst args) in
          let actual = function
            | _,Arg (a,_) -> read a
            | _ -> fail loc "supply every argument of the worker" in
          item op (["name",`String name; "args",`List (List.map actual args)] @ extra @ labels)
      | "traversal" ->
          Traversal.capture ~reserve:fresh
            ~apply:(apply ctx) ~read ~ty
            desc.val_uid name loc args
      | "constructor" -> Choices.construct loc ty name (List.map arg args)
      | "integer_call" ->
          if not (Data.integer e.exp_type) then fail loc "write the type of one of the operands, as in (n : int), because %s also accepts other types" name;
          Pure_expr.integer fresh loc name (List.map arg args)
      | _ -> item op (["name",`String name; "args",`List (List.map arg args)] @ extra)
      end
  | Texp_sequence (({exp_desc=Texp_assert (test,_);_} as check),_,body) ->
      annotations check.exp_extra;
      item "assert" ["check",span check.exp_loc; "args",`List [read test; read body]]
  | Texp_assert (test,_) ->
      item "unreachable" ["check",span loc; "test",read test]
  | Texp_ifthenelse (test,yes,Some no) ->
      item "if" ["args",`List (List.map read [test;yes;no])]
  | Texp_let (Nonrecursive,[{vb_pat={pat_desc=Tpat_var {id;_};_};vb_expr={exp_desc=Texp_function _;_} as value;_}],body) ->
      ctx.locals <- (id,value) :: ctx.locals;
      read body
  | Texp_let (Recursive,[binding],body) ->
      let_rec ctx binding;
      read body
  | Texp_let (Recursive,_,_) -> fail loc "define one recursive function at a time"
  | Texp_let (Nonrecursive,[{vb_pat=p;vb_expr=value;_}],body) ->
      let value = read value in
      let pat = pattern ctx p in
      if not (product_pattern p) then
        fail p.pat_loc "use an exhaustive match to unpack a local value";
      item "let" ["pattern",pat; "value",value; "body",read body]
  | Texp_match (arg,_,cases,[],Total) ->
      let plain c = match split_pattern c.c_lhs,c.c_cont with
        | (Some p,None),None -> p,c.c_guard,c.c_rhs
        | _ -> fail c.c_lhs.pat_loc "effects are outside the pure fragment" in
      let of_type () = Data.read ctx.types arg.exp_loc arg.exp_type in
      let cases = List.map plain cases in
      matching ctx loc ty of_type (read arg) cases
  | Texp_match _ -> fail loc "expected an exhaustive match without effects"
  | Texp_open ({open_expr;_},body) when Data.opens ctx.providers open_expr -> read body
  | _ -> fail loc "unsupported expression in a pure module"

(* Give a callback all of its arguments. A function that is defined on the spot is written out,
   with new variables each time. *)
and apply ctx f result args =
  annotations f.exp_extra;
  let loc = f.exp_loc in
  let known = ctx.slots in
  let body = match f.exp_desc with
    | Texp_function {params;body=Tfunction_body body;_} when List.compare_lengths params args = 0 ->
        let patterns = List.map (fun p -> pattern ctx (argument ~top:true p)) params in
        List.fold_right2 (fun pat value body -> node loc result "let" ["pattern",pat; "value",value; "body",body])
          patterns args (expression ctx body)
    | Texp_function {params=[];body=Tfunction_cases {fc_cases=c :: _ as cases;fc_partial=Total;fc_exp_extra;_};_} ->
        annotations (List.map (fun extra -> extra,loc,[]) fc_exp_extra);
        let subject = match args with [x] -> x | _ -> fail loc "supply one argument" in
        let of_type () = Data.read ctx.types c.c_lhs.pat_loc c.c_lhs.pat_type in
        matching ctx loc result of_type subject (List.map plain cases)
    | Texp_ident {path=Pident id;_} when List.exists (fun (other,_) -> Ident.same id other) ctx.locals ->
        let _,f = List.find (fun (other,_) -> Ident.same id other) ctx.locals in
        ctx.copies <- ctx.copies + 1;
        if ctx.copies > longest_unfolding then fail loc "move %s to the top level, because it is used too often here" (Ident.name id);
        apply ctx f result args
    | Texp_ident {path=Pident id;_} when inner ctx id <> None ->
        let i = Option.get (inner ctx id) in
        if List.length args <> i.fn.arity then fail loc "supply %d arguments to %s" i.fn.arity (Ident.name id);
        call_inner ctx loc result i args
    | Texp_ident _ when (match listed f with Some (_,n) -> n = List.length args | None -> false) ->
        list_function ctx loc result f (List.map (fun x -> Given x) args)
    | Texp_apply (g,first,_,_,_,_) when listed g <> None ->
        let first = List.map (fun e -> Source e) (given loc first) in
        if Option.map snd (listed g) <> Some (List.length first + List.length args) then fail loc "supply every argument here";
        list_function ctx loc result g (first @ List.map (fun x -> Given x) args)
    | Texp_ident {path;desc;_} ->
        let named kind name extra = node loc result kind (["name",`String name; "args",`List args] @ extra) in
        (match variable ctx f.exp_type path,args with
         | Some slot,[_] -> named "apply" (Path.name path) ["slot",`Int slot]
         | _ ->
           match callee ctx loc path desc.val_uid (List.length args) with
           | ("call" | "import") as kind,name,extra -> named kind name extra
           | "integer_call",name,_ -> Pure_expr.integer (fun () -> reserve ctx) loc name args
           | "primitive",name,_ when not (List.mem name comparisons) -> named "primitive" name []
           | "constructor",name,_ -> Choices.construct loc result name args
           | _,name,_ -> fail loc "write a function for %s, as in (fun x -> ...)" name)
    | Texp_apply (f,first,_,_,_,_) ->
        apply ctx f result (List.map (fun e ->
          if simple e then expression ctx e else fail e.exp_loc "name this value before the function that uses it") (given loc first) @ args)
    | _ -> fail loc "use a function by name, or write it here as in (fun x -> ...)" in
  ctx.slots <- known;
  body

(* Make a function of its own. [define] reads its parameters and its body in a new context. The
   first reading finds what it uses from outside, after what always comes [first], and the second
   one can pass that on. *)
and lift : 'a. ?first:_ -> context -> _ -> label:string -> id:Ident.t -> ?uid:string -> arity:int -> (context -> inner -> _) -> inner =
  fun ?(first=[]) ctx loc ~label ~id ?uid ~arity define ->
  let { codes; known; taken } = ctx.lifted and wraps = !(ctx.wraps) in
  let rec unused name = if List.mem name taken then unused (name ^ "_") else name in
  let name = unused (ctx.owner ^ "_" ^ label) in
  let uid = Option.value uid ~default:("lifted." ^ name) in
  let attempt outside =
    ctx.lifted.codes <- codes;
    ctx.lifted.taken <- name :: taken;
    ctx.wraps := wraps;
    let i = {fn={id; uid; name; arity}; outside} in
    ctx.lifted.known <- i :: known;
    let types = Data.scope ~providers:ctx.providers ctx.types.families in
    let inside = {ctx with types; slots=[]; next_slot=0; tests=None; cell=None; copies=0; captured=[]; owner=name; enclosing=Some ctx; invariant=None} in
    let hold (id,ty) =
      let read = Data.parameter types loc ty in
      node loc read "bind" ["slot",`Int (capture inside id ty); "name",`String (Ident.name id)],read in
    let held,kinds = List.split (List.map hold outside) in
    let patterns,inputs,output,code = define inside i in
    let code = `Assoc (["kind",`String "function"; "name",`String name; "uid",`String uid; "span",span loc;
                        "recursive",`Bool true; "inside",`String (root ctx); "arity",`Int (Data.arity types);
                        "inputs",`List (kinds @ inputs); "output",output;
                        "params",`List (held @ patterns); "check",`Null] @ code) in
    ctx.lifted.codes <- code :: ctx.lifted.codes;
    i,List.rev_map (fun (id,_,ty) -> id,ty) inside.captured in
  fst (attempt (snd (attempt first)))

and let_rec ctx binding =
  let loc = binding.vb_loc in
  let id,uid = match binding.vb_pat.pat_desc with
    | Tpat_var {id;uid;_} -> id,uid
    | _ -> fail loc "expected a named function" in
  (* A function that is written out more than once can have it inside. *)
  if inner ctx id = None then begin
    let params,body = match binding.vb_expr.exp_desc with
      | Texp_function {params;body;_} -> params,body
      | _ -> fail loc "expected a function definition for %s" (Ident.name id) in
    annotations binding.vb_expr.exp_extra;
    let define ctx _ =
      let given = List.map (fun p -> argument ~top:true p) params in
      let rest,output,cases = match body with
        | Tfunction_body e -> [],e.exp_type,[]
        | Tfunction_cases {fc_partial=Total;fc_cases=c :: _ as cases;fc_ret_type;_} -> [c.c_lhs],fc_ret_type,cases
        | Tfunction_cases _ -> fail loc "expected an exhaustive function" in
      let inputs = List.map (fun (p : pattern) -> Data.parameter ctx.types p.pat_loc p.pat_type) (given @ rest) in
      let output = Data.signature ctx.types loc output in
      let patterns = List.map (pattern ctx) given in
      match body,rest with
      | Tfunction_body e,_ -> patterns,inputs,output,["body",expression ctx e]
      | _,subject :: _ ->
          let ty = Data.read ctx.types loc subject.pat_type in
          Pure_expr.local ~ty (fun () -> reserve ctx) loc "arg" (fun pat x ->
            patterns @ [pat],inputs,output,["body",matching ctx loc output (fun () -> ty) x (List.map plain cases)])
      | _ -> assert false in
    let arity = Typedtree.function_arity params body in
    ignore (lift ctx loc ~label:(Ident.name id) ~id ~uid:(Format.asprintf "%a" Shape.Uid.print uid) ~arity define)
  end

(* [f] is a function of [List] with all of its arguments. *)
and list_function ctx loc ty f args =
  let name,arity = Option.get (listed f) in
  let types,result = arrows f.exp_type in
  let kinds = Lists.parts name types and parts = Lists.parts name args in
  let define ctx i =
    let read ty = Data.parameter ctx.types loc ty in
    let list = read kinds.list in
    (* The reversed list is empty at first. *)
    let kept = if name = "rev" then Some list else Option.map read kinds.kept in
    let output = Data.signature ctx.types loc result in
    let code pattern x subject_pattern subject =
      let again kept rest = call_inner ctx loc output i (Option.to_list kept @ [rest]) in
      Option.to_list pattern @ [subject_pattern],Option.to_list kept @ [list],output,
      ["body",list_body ctx loc name parts kinds ~again ~list ~output ~kept:x subject] in
    let fresh () = reserve ctx in
    Pure_expr.local ~ty:list fresh loc "list" (fun subject_pattern subject ->
      match kept with
      | None -> code None None subject_pattern subject
      | Some ty -> Pure_expr.local ~ty fresh loc "kept" (fun pattern x -> code (Some pattern) (Some x) subject_pattern subject)) in
  let id = Ident.create_local name in
  let invariant = if name = "fold_left" then ctx.invariant else None in
  let first = Option.map (fun v -> v.givens) invariant in
  let apply ctx ty args = match parts.callback with
    | Some (Source f) -> apply ctx f ty args
    | _ -> fail loc "write the function here, as in (fun x -> ...), or use its name" in
  let promise =
    if not (List.mem name Lists.promises) then None
    else
      let define ctx _ =
        let list = Data.parameter ctx.types loc kinds.list in
        let ty = Data.signature ctx.types loc result in
        let fresh () = reserve ctx in
        Pure_expr.local ~ty:list fresh loc "list" (fun given _ -> Pure_expr.local ~ty fresh loc "result" (fun answer x ->
          [given;answer],[list;ty],Pure_expr.bool_type,["body",Lists.promise ~reserve:fresh ~apply:(apply ctx) loc name ~ty x])) in
      Some (lift ctx loc ~label:(name ^ "_after") ~id:(Ident.create_local name) ~arity:2 define) in
  let first = match promise with Some p -> Some p.outside | None -> first in
  let i = lift ?first ctx loc ~label:name ~id ~arity define in
  Option.iter (keep ctx loc) invariant;
  Option.iter (fun p -> match ctx.lifted.codes with
    | `Assoc code :: rest -> ctx.lifted.codes <- `Assoc (code @ ["ensures",`Assoc ["name",`String p.fn.name; "span",span loc]]) :: rest
    | _ -> assert false) promise;
  let read = function Source e -> expression ctx e | Given x -> x in
  let kept = if name = "rev" then Some (Lists.empty loc ty) else Option.map read parts.kept in
  call_inner ctx loc ty i (Option.to_list kept @ [read parts.list])

(* The invariant holds for the accumulator before and after the fold that was just lifted. Both
   become predicates about its arguments. *)
and keep ctx loc v =
  if v.used then fail loc "a function with an invariant has one fold";
  v.used <- true;
  match ctx.lifted.codes with
  | `Assoc fold :: rest ->
      let get key = List.assoc key fold in
      let items = function `List xs -> xs | _ -> [] and text = function `String s -> s | _ -> "" in
      let name = text (get "name") and inputs = items (get "inputs") and output = get "output" in
      let count = List.length v.givens in
      let known name = match List.find_opt (fun fn -> fn.name = name) ctx.functions with
        | Some fn -> fn
        | None -> fail loc "define %s before the function with this rule" name in
      let predicate suffix types tests =
        let slot i ty op extra = node loc ty op (("slot",`Int i) :: extra) in
        let holds (name,extra) =
          let args = List.filteri (fun i _ -> i < count || Some i = extra) (List.mapi (fun i ty -> slot i ty "var" []) types) in
          let fn = known name in
          if List.length args <> fn.arity then fail loc "expected %d arguments to %s, the inputs and the accumulator" (List.length args) name;
          node loc Pure_expr.bool_type "call" ["name",`String name; "args",`List args; "uid",`String fn.uid] in
        let both a b = node loc Pure_expr.bool_type "primitive" ["name",`String "&&"; "args",`List [a;b]] in
        let tests = List.map holds tests in
        let body = List.fold_left both (List.hd tests) (List.tl tests) in
        let own = name ^ "_" ^ suffix in
        `Assoc ["kind",`String "function"; "name",`String own; "uid",`String (text (get "uid") ^ "." ^ suffix); "span",get "span";
                "recursive",`Bool false; "inside",`String (root ctx); "arity",get "arity"; "inputs",`List types; "output",Pure_expr.bool_type;
                "params",`List (List.mapi (fun i ty -> slot i ty "bind" ["name",`String (Printf.sprintf "x%d" i)]) types);
                "check",`Null; "body",body] in
      let keeps,at = v.keeps in
      let accumulator = List.length inputs - 2 in
      let accepts = List.map (fun name -> name,None) (Option.to_list v.accepts) in
      let before = predicate "before" inputs (accepts @ [keeps,Some accumulator]) in
      let after = predicate "after" (inputs @ [output]) [keeps,Some (List.length inputs)] in
      let rule suffix = `Assoc ["name",`String (name ^ "_" ^ suffix); "span",at] in
      ctx.lifted.codes <- `Assoc (fold @ ["requires",rule "before"; "ensures",rule "after"]) :: after :: before :: rest
  | _ -> assert false

and list_body : 'a. context -> _ = fun ctx loc name (parts : argument Lists.parts) (kinds : Types.type_expr Lists.parts) ~again ~list ~output ~kept subject ->
  let item = match list with `List [_;_;item] -> item | _ -> fail loc "expected a list" in
  let apply ty args = match parts.callback with
    | Some (Source f) -> apply ctx f ty args
    | _ -> fail loc "write the function here, as in (fun x -> ...), or use its name" in
  let same a b =
    let family = match kinds.kept with
      | Some ty when Data.ordered ty -> ["family",`String "int"]
      | Some ty -> (match Data.enumeration ctx.types ty with Some family -> ["family",`String family] | None -> [])
      | None -> [] in
    node loc Pure_expr.bool_type "primitive" (["name",`String "="; "args",`List [a;b]] @ family) in
  Lists.body ~reserve:(fun () -> reserve ctx) ~apply ~again ~same loc name ~item ~list ~ty:output ~kept subject

and matching ctx loc ty of_type subject cases =
  if List.exists (fun (p,_,_) -> Constant_match.tested p) cases then
    let of_type = of_type () in
    Pure_expr.local ~ty:of_type (fun () -> reserve ctx) loc "subject" (fun pat x ->
      node loc ty "let" ["pattern",pat; "value",subject; "body",chain ctx loc of_type ty x cases])
  else node loc ty "match" ["subject",subject;
         "cases",`List (List.concat_map (fun (p,guard,rhs) -> clauses ctx p guard rhs) cases)]

and chain ctx loc of_type result subject cases =
  (* An alias stands for the whole value, so it binds the subject too. *)
  let name (p : pattern) = match p.pat_desc with
    | Tpat_alias {id;_} -> bind_variable ctx loc of_type id
    | _ -> pattern ctx p in
  Constant_match.chain ~reserve:(fun () -> reserve ctx) ~name ~read:(expression ctx)
    loc of_type result subject cases

(* If the guard fails, OxCaml goes on with the next case, and not with another alternative of
   this one. That is the same only if the alternatives don't bind anything. *)
and clauses ctx (p : pattern) guard rhs =
  let split = match guard with
    | Some _ when pat_bound_idents p <> [] -> [p]
    | _ -> Constant_match.alternatives p in
  List.map (fun p -> clause ctx p guard rhs) split

and clause ctx p guard rhs =
  ctx.tests <- Some [];
  let pat = pattern ctx p in
  let tests = List.rev (Option.get ctx.tests) in
  ctx.tests <- None;
  let both a b = node p.pat_loc Pure_expr.bool_type "primitive" ["name",`String "&&"; "args",`List [a;b]] in
  let guard = match tests @ Option.to_list (Option.map (expression ctx) guard) with
    | [] -> []
    | first :: rest -> ["guard",List.fold_left both first rest] in
  `Assoc (["pattern",pat; "body",expression ctx rhs] @ guard)

and branch ctx c =
  if c.c_cont <> None then fail c.c_lhs.pat_loc "expected a plain case";
  clauses ctx c.c_lhs c.c_guard c.c_rhs
