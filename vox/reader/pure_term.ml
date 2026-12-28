(* Read an expression of a pure function. Functions inside it are written out where they are used.
   Those that call themselves, and those of [List], become functions of their own. *)
open Typedtree
open Frontend
open Pure_context
open Lifted

let assigns = "assign to a reference in a statement of its own, and not on the way to a value"

let constant_of e = match e.exp_desc with Texp_constant (Const_int n) -> Some n | _ -> None

(* [fun p q -> body], for a function of this type. *)
let rec lambdas loc ty patterns (body : Reader_json.t) =
  match patterns with
  | [] -> body
  | p :: rest -> node loc ty "lambda" ["pattern",p; "body",lambdas loc (Data.applied ty) rest body]

let is_function ty = match Types.get_desc ty with Tarrow _ -> true | _ -> false

(* An expression that changes no reference of the function around it. *)
let rec pure ctx e =
  if Statements.assigned ctx e <> [] then fail e.exp_loc "%s" assigns;
  Statements.fork ctx (fun ctx -> expression ctx e)

and expression ctx e =
  annotations e.exp_extra;
  let loc = e.exp_loc in
  let ty = Data.read ~callback:true ctx.types loc e.exp_type in
  let item = node loc ty in
  let read = pure ctx in
  let last ?(facts=[]) e = Statements.fork ctx (fun ctx -> Facts.add ctx facts; expression ctx e) in
  let tested = Facts.tested ~read:pure ctx in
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
          | _ when is_function e.exp_type -> waiting ctx e ty
          | _ -> fail loc "expected a local value or a function %s" (Ident.name id)
      end
  | Texp_ident {path=Pdot (base,_) as p;_} when Data.library ctx.providers base ->
      fail loc "%s is not a number, a character, a Boolean or text. Export a function that returns it" (Path.name p)
  (* An operator, or a function of [List] or [Option]. *)
  | Texp_ident _ when is_function e.exp_type -> waiting ctx e ty
  | Texp_function {params;body=Tfunction_body e;_} ->
      let patterns = List.map (fun p -> pattern ctx (argument p)) params in
      lambdas loc ty patterns (read e)
  | Texp_function {params;body=Tfunction_cases {fc_cases;fc_partial=Total;fc_exp_extra;_};_} ->
      annotations (List.map (fun extra -> extra,loc,[]) fc_exp_extra);
      let patterns = List.map (fun p -> pattern ctx (argument p)) params in
      let last = List.fold_left (fun ty _ -> Data.applied ty) ty params in
      lambdas loc ty patterns (node loc last "lambda_cases" ["cases",`List (List.concat_map (branch ctx) fc_cases)])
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
  | Texp_apply _ when is_function e.exp_type -> waiting ctx e ty
  | Texp_apply ({exp_desc=Texp_ident {path=p;desc;_};exp_extra;_},args,_,_,_,None)
    when Path.same p Parallel_call.init ->
      annotations exp_extra;
      item "init" (Parallel_call.capture ~annotations ~pattern:(pattern ctx) ~read desc.val_uid e args)
  | Texp_apply ({exp_desc=Texp_ident {path=p;_};exp_extra;_},[Nolabel,Arg (arg,_)],_,_,_,None)
    when Path.same p Counter.deref ->
      annotations exp_extra;
      begin match arg.exp_desc with
      | Texp_ident {path=Pident id;_} when Option.fold ~none:true ~some:(fun (cell,_) -> not (Ident.same cell id)) ctx.cell ->
          begin match variable ctx e.exp_type (Pident id) with
          | Some slot -> item "var" ["slot",`Int slot]
          | None -> fail loc "read only a reference that this function makes"
          end
      | _ -> Counter.read_cell loc ctx.cell arg
      end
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
  | Texp_apply (f,first :: (_ :: _ as args),_,_,_,_) when adapter f <> None ->
      annotations f.exp_extra;
      adapted ctx loc ty (Option.get (adapter f)) (List.hd (given loc [first])) (List.map read (given loc args))
  | Texp_apply ({exp_desc=Texp_ident {path=p;_};exp_extra;_},[_,Arg (x,_);_,Arg (f,_)],_,_,_,_) when Path.same p (path ["|>"]) ->
      annotations exp_extra;
      apply ctx f ty [read x]
  | Texp_apply ({exp_desc=Texp_ident {path=p;_};exp_extra;_},[_,Arg (f,_);_,Arg (x,_)],_,_,_,_) when Path.same p (path ["@@"]) ->
      annotations exp_extra;
      apply ctx f ty [read x]
  | Texp_apply ({exp_desc=Texp_ident {path=Pident id;_};exp_extra;_} as f,args,_,_,_,_) when List.exists (fun (other,_) -> Ident.same id other) ctx.locals ->
      annotations exp_extra;
      apply ctx f ty (List.map read (given loc args))
  | Texp_apply ({exp_desc=Texp_ident {path=p;_};exp_extra;_},[Nolabel,Arg (a,_);Nolabel,Arg (b,_)],_,_,_,_)
    when List.exists (fun name -> Path.same p (path [name])) ("/" :: "mod" :: Pure_expr.bits) && Pure_expr.special (Path.last p) (constant_of a) (constant_of b) ->
      annotations exp_extra;
      if e.exp_attributes <> [] then fail loc "this operation can't wrap around";
      Pure_expr.with_constant (fun () -> reserve ctx) loc (Path.last p) (read a) (read b) (constant_of a) (constant_of b)
  | Texp_apply ({exp_desc=Texp_function _ | Texp_apply _;_} as f,args,_,_,_,_) -> apply ctx f ty (List.map read (given loc args))
  | Texp_apply ({exp_desc=Texp_ident {path;desc;_};exp_extra;exp_loc;exp_type;_},args,_,_,_,_) ->
      annotations exp_extra;
      let op,name,origin = match variable ctx exp_type path with
        | Some slot -> "apply",Path.name path,["slot",`Int slot]
        | None -> callee ctx exp_loc path desc.val_uid (List.length args) in
      let arg = function
        | Types.Nolabel,Arg (a,_) -> read a
        | Types.Labelled ("prefix" | "suffix"),Arg (a,_) when op = "primitive" -> read a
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
      | "identity" -> arg (List.hd args)
      | "character_call" -> Pure_expr.character fresh loc name (arg (List.hd args))
      | "part" -> Pure_expr.part fresh loc name (arg (List.hd args))
      | "integer_call" ->
          let known = match name,args with
            | "compare",(_,Arg (a,_)) :: _ -> Data.ordered a.exp_type
            | _ -> Data.integer e.exp_type in
          if not known then fail loc "write the type of one of the operands, as in (n : int), because %s also accepts other types" name;
          Pure_expr.integer fresh loc name (List.map arg args)
      | _ -> item op (["name",`String name; "args",`List (List.map arg args)] @ extra)
      end
  | Texp_sequence (({exp_desc=Texp_assert (test,_);_} as check),_,body) ->
      annotations check.exp_extra;
      item "assert" ["check",span check.exp_loc; "args",`List [read test; last ~facts:(tested test true) body]]
  | Texp_sequence (first,_,next) -> Statements.run statements ctx first (fun ctx -> expression ctx next)
  | Texp_assert (test,_) ->
      item "unreachable" ["check",span loc; "test",read test]
  | Texp_ifthenelse (test,yes,no) ->
      let no = match no with Some no -> last ~facts:(tested test false) no | None -> Pure_expr.nothing loc in
      item "if" ["args",`List [read test; last ~facts:(tested test true) yes; no]]
  | Texp_let _ | Texp_open _ -> definition ctx e expression
  | Texp_match _ -> cases ctx e ty expression
  | _ -> fail loc "unsupported expression in a pure module"

and statements = {Statements.read=(fun ctx e -> pure ctx e);
  pattern=pattern; bind=(fun ctx e next -> definition ctx e next); cases=(fun ctx e ty last -> cases ctx e ty last)}

(* The definition in front of an expression. [next] reads what follows. *)
and definition ctx e next =
  let loc = e.exp_loc in
  match e.exp_desc with
  | Texp_let (Nonrecursive,[{vb_pat={pat_desc=Tpat_var {id;_};_};vb_expr={exp_desc=Texp_function _;_};_} as binding],body) ->
      ctx.locals <- (id,binding) :: ctx.locals;
      next ctx body
  | Texp_let (Nonrecursive,[{vb_pat={pat_desc=Tpat_var {id;_};_};vb_expr={exp_desc=Texp_apply ({exp_desc=Texp_ident {path=p;_};exp_extra;_},[Nolabel,Arg (first,_)],_,_,_,_);_};_}],body)
    when Path.same p (path ["ref"]) ->
      annotations exp_extra;
      Statements.create ctx loc id first.exp_type (pure ctx first) (fun ctx -> next ctx body)
  | Texp_let (Recursive,[binding],body) ->
      let_rec ctx binding;
      next ctx body
  | Texp_let (Recursive,_,_) -> fail loc "define one recursive function at a time"
  | Texp_let (Nonrecursive,(first :: (_ :: _ as others)),body) ->
      (* The names are resolved, so no value can use one of the others by mistake. *)
      let rest = {e with exp_desc=Texp_let (Nonrecursive,others,body); exp_extra=[]} in
      definition ctx {e with exp_desc=Texp_let (Nonrecursive,[first],rest)} next
  | Texp_let (Nonrecursive,[{vb_pat=p;vb_expr=given;_}],body) ->
      let value = pure ctx given in
      let known = match p.pat_desc with Tpat_var {id;_} -> Facts.defined ctx id given | _ -> [] in
      let pat = pattern ctx p in
      Facts.add ctx known;
      if not (product_pattern p) then
        fail p.pat_loc "use an exhaustive match to unpack a local value";
      Statements.bind_in loc pat value (next ctx body)
  | Texp_open ({open_expr;_},body) when Data.opens ctx.providers open_expr -> next ctx body
  | _ -> fail loc "unsupported definition in a pure module"

(* A match with an answer of type [ty]. [last] reads what a case gives. *)
and cases ctx e ty last =
  let loc = e.exp_loc in
  match e.exp_desc with
  | Texp_match (arg,_,cases,[],Total) ->
      let plain c = match split_pattern c.c_lhs,c.c_cont with
        | (Some p,None),None -> p,c.c_guard,c.c_rhs
        | _ -> fail c.c_lhs.pat_loc "effects are outside the pure fragment" in
      let of_type () = Data.read ctx.types arg.exp_loc arg.exp_type in
      let cases = List.map plain cases in
      matching ~last ctx loc ty of_type (pure ctx arg) cases
  | _ -> fail loc "expected an exhaustive match without effects"

(* Read [next] with variables for these values, so that it can use them twice. *)
and with_names ctx loc values next =
  match values with
  | [] -> next []
  | value :: rest ->
      Pure_expr.local ~ty:(Pure_expr.type_of value) (fun () -> reserve ctx) loc "x" (fun pat x ->
        Statements.bind_in loc pat value (with_names ctx loc rest (fun xs -> next (x :: xs))))

(* Give a callback all of its arguments. A function that is defined on the spot is written out,
   with new variables each time. *)
and apply ctx f result args =
  annotations f.exp_extra;
  let loc = f.exp_loc in
  let known = ctx.slots in
  (* The arguments that a function has already. Each call reads them again. *)
  let named_before e = if not (simple e) then fail e.exp_loc "name this value before the function that uses it" in
  let early first = List.map (fun e -> named_before e; pure ctx e) (given loc first) in
  let named params args body =
    let patterns = List.map (fun p -> pattern ctx (argument ~top:true p)) params in
    List.fold_right2 (fun pat value body -> node loc result "let" ["pattern",pat; "value",value; "body",body])
      patterns args (body ()) in
  let body = match f.exp_desc with
    | Texp_function {params;body=Tfunction_body body;_} when List.compare_lengths params args = 0 ->
        named params args (fun () -> pure ctx body)
    | Texp_function {params;body=Tfunction_cases {fc_cases=c :: _ as cases;fc_partial=Total;fc_exp_extra;_};_}
      when List.length args = List.length params + 1 ->
        annotations (List.map (fun extra -> extra,loc,[]) fc_exp_extra);
        let first = List.filteri (fun i _ -> i < List.length params) args and subject = List.nth args (List.length params) in
        let of_type () = Data.read ctx.types c.c_lhs.pat_loc c.c_lhs.pat_type in
        named params first (fun () -> matching ctx loc result of_type subject (List.map plain cases))
    | Texp_function _ -> fail loc "supply every argument here"
    | Texp_ident {path=Pident id;_} when List.exists (fun (other,_) -> Ident.same id other) ctx.locals ->
        let _,binding = List.find (fun (other,_) -> Ident.same id other) ctx.locals in
        ctx.copies <- ctx.copies + 1;
        if ctx.copies > longest_unfolding then fail loc "move %s to the top level, because it is used too often here" (Ident.name id);
        let call args = apply ctx binding.vb_expr result args in
        (* Only a function that belongs with others that need each other has a rule here. *)
        (match Markers.rule "vox.requires" binding.vb_attributes with
        | None -> call args
        | Some (rule,_) ->
            with_names ctx loc args (fun args ->
              node loc result "assert" ["check",span loc; "callee",`String (Ident.name id); "args",`List [Lifted.obeys ctx loc rule args;call args]]))
    | Texp_ident {path=Pident id;_} when inner ctx id <> None ->
        let i = Option.get (inner ctx id) in
        if List.length args <> i.fn.arity then fail loc "supply %d arguments to %s" i.fn.arity (Ident.name id);
        call_inner ctx loc result i args
    | Texp_ident _ when (match listed f with Some (_,n) -> n = List.length args | None -> false) ->
        list_function ctx loc result f (List.map (fun x -> Given x) args)
    | Texp_apply (g,first :: more,_,_,_,_) when adapter g <> None ->
        let first = List.hd (given loc [first]) in
        if adapter g = Some "const" then named_before first;
        adapted ctx loc result (Option.get (adapter g)) first (early more @ args)
    | Texp_apply (g,first,_,_,_,_) when listed g <> None ->
        let first = List.map (fun e -> Source e) (given loc first) in
        if Option.map snd (listed g) <> Some (List.length first + List.length args) then fail loc "supply every argument here";
        list_function ctx loc result g (first @ List.map (fun x -> Given x) args)
    | Texp_ident {path;desc;_} ->
        let named kind name extra = node loc result kind (["name",`String name; "args",`List args] @ extra) in
        (match variable ctx f.exp_type path with
         | Some slot -> named "apply" (Path.name path) ["slot",`Int slot]
         | None ->
           match callee ctx loc path desc.val_uid (List.length args) with
           | ("call" | "import") as kind,name,extra -> named kind name extra
           | "integer_call",name,_ -> Pure_expr.integer (fun () -> reserve ctx) loc name args
           | "primitive",name,_ when not (List.mem name comparisons) -> named "primitive" name []
           | "constructor",name,_ -> Choices.construct loc result name args
           | "identity",_,_ -> List.hd args
           | "character_call",name,_ -> Pure_expr.character (fun () -> reserve ctx) loc name (List.hd args)
           | "part",name,_ -> Pure_expr.part (fun () -> reserve ctx) loc name (List.hd args)
           | "primitive",name,_ when Data.ordered (List.hd (fst (arrows f.exp_type))) -> named "primitive" name ["family",`String "int"]
           | _,name,_ -> fail loc "write a function for %s, as in (fun x -> ...)" name)
    | Texp_apply (f,first,_,_,_,_) ->
        apply ctx f result (early first @ args)
    | _ -> fail loc "use a function by name, or write it here as in (fun x -> ...)" in
  ctx.slots <- known;
  body

(* A function that still waits for arguments, as in [List.filter (cheap limit)] or [sort before].
   It is the same as [fun x -> cheap limit x]. *)
and waiting ctx f ty =
  let loc = f.exp_loc in
  let rec go given = function
    | `List [`String "arrow"; _; result] as ty -> one ty given (fun given -> apply ctx f result (List.rev given))
    | ty -> one ty given (fun given -> go given (Data.applied ty))
  and one ty given body =
    let input = match ty with `List (_ :: input :: _) -> input | _ -> fail loc "supply every argument here" in
    Pure_expr.local ~ty:input (fun () -> reserve ctx) loc "x" (fun pattern x -> lambdas loc ty [pattern] (body (x :: given))) in
  go [] ty

and let_rec ctx binding =
  let loc = binding.vb_loc in
  let id,uid = match binding.vb_pat.pat_desc with
    | Tpat_var {id;uid;_} -> id,uid
    | _ -> fail loc "expected a named function" in
  let make () =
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
    lift ctx loc ~source:binding.vb_expr ~label:(Ident.name id) ~id ~uid:(Format.asprintf "%a" Shape.Uid.print uid) ~arity define,`Null in
  (* A function that is written out more than once can have it inside. *)
  let i,_ = once ctx binding.vb_expr make in
  ctx.lifted.known <- i :: ctx.lifted.known

(* [f] is a function of [List] with all of its arguments. *)
and list_function ctx loc ty f args = library ctx loc ty f (fst (Option.get (listed f))) (arrows f.exp_type) args

(* What a function of [Fun] makes of [first], with the arguments of the new function. *)
and adapted ctx loc result name first args =
  match name,args with
  | "negate",[_] -> node loc result "primitive" ["name",`String "not"; "args",`List [apply ctx first result args]]
  | "flip",[a;b] -> apply ctx first result [b;a]
  (* An argument that isn't used can still go wrong. *)
  | "const",[_] -> with_names ctx loc args (fun _ -> pure ctx first)
  | _ -> fail loc "supply every argument to the function from Fun.%s" name

(* The function [name] of [List] with these types, for the call of [f]. *)
and library ctx loc ty f name (types,result) args =
  match List.assoc_opt name Lists.partial with
  | None -> total ctx loc ty f name (types,result) args
  | Some (name,exception_) ->
      let family = Data.option ty in
      let found = total ctx loc family f name (types,Predef.type_option result) args in
      Pure_expr.local ~ty (fun () -> reserve ctx) loc "part" (fun part x ->
        let case tag args body = `Assoc ["pattern",Lists.construct loc family "option" tag args; "body",body] in
        node loc ty "match" ["subject",found; "cases",`List
          [case "None" [] (node loc ty "raise" ["name",`String exception_]); case "Some" [part] x]])

and total ctx loc ty f name (types,result) args =
  let arity = List.assoc name Lists.functions in
  let kinds = Lists.parts name types and parts = Lists.parts name args in
  (match parts.callback,kinds.callback with
  | Some (Source f),Some ty when Lists.sorts name -> check_order ctx ~element:(List.hd (fst (arrows ty))) name f
  | _ -> ());
  let define ?(join=fun _ _ _ -> assert false) name (parts : argument Lists.parts) (kinds : Types.type_expr Lists.parts) result ctx i =
    let read ty = Data.parameter ctx.types loc ty in
    let list = read kinds.list in
    let kept = match Lists.starts loc name with
      | Some (ty,_) -> Some ty
      | None -> Option.map read kinds.kept in
    let output = Data.signature ctx.types loc result in
    let code pattern x subject_pattern subject =
      let again kept rest = call_inner ctx loc output i (Option.to_list kept @ [rest]) in
      Option.to_list pattern @ [subject_pattern],Option.to_list kept @ [list],output,
      ["body",list_body ~join:(join ctx) ctx loc name parts kinds ~again ~list ~output ~kept:x subject] in
    let fresh () = reserve ctx in
    Pure_expr.local ~ty:list fresh loc "list" (fun subject_pattern subject ->
      match kept with
      | None -> code None None subject_pattern subject
      | Some ty -> Pure_expr.local ~ty fresh loc "kept" (fun pattern x -> code (Some pattern) (Some x) subject_pattern subject)) in
  (* No variable of the source has a dot in its name. *)
  let id = own ctx f ("List." ^ name) in
  let invariant = match ctx.rules with
    | Some ({keeps=Some keeps;_} as v) when name = "fold_left" -> Some (v,keeps)
    | _ -> None in
  let apply ctx ty args = match parts.callback with
    | Some (Source f) -> apply ctx f ty args
    | _ -> fail loc "write the function here, as in (fun x -> ...), or use its name" in
  let make () =
    let promise =
      if not (List.mem name Lists.promises) then None
      else
        let define ctx _ =
          let list = Data.parameter ctx.types loc kinds.list in
          let ty = Data.signature ctx.types loc result in
          let fresh () = reserve ctx in
          Pure_expr.local ~ty:list fresh loc "list" (fun given _ -> Pure_expr.local ~ty fresh loc "result" (fun answer x ->
            [given;answer],[list;ty],Pure_expr.bool_type,["body",Lists.promise ~reserve:fresh ~apply:(apply ctx) loc name ~ty x])) in
        Some (lift ~total:true ctx loc ~source:f ~label:(name ^ "_after") ~id:(own ctx f ("List." ^ name ^ "_after")) ~arity:2 define) in
    let first = match promise with Some p -> Some p.outside | None -> Option.map (fun (v,_) -> v.givens) invariant in
    (* A fold keeps the accumulator. *)
    let given = Option.map (fun (v,keeps) ->
      claim loc v;
      let id name = own ctx f name in
      let holds x = [named loc keeps (v.givens @ [id x,result])] in
      {params=[id "accumulator";id "list"]; before=holds "accumulator"; answer=Some (id "answer"); after=holds "answer"}) invariant in
    let join =
      Option.map (fun helper ->
        let sorts = Lists.sorts name in
        let callback = if sorts then parts.callback else None in
        let kept = match kinds.callback with Some f when sorts -> List.hd (fst (arrows f)) | _ -> result in
        let define = define helper {parts with callback} {callback=None; kept=Some kept; list=result} result in
        let i = lift ctx loc ~source:f ~label:helper ~id:(own ctx f ("List." ^ helper)) ~arity:2 define in
        fun ctx a b -> call_inner ctx loc (Data.signature ctx.types loc result) i (if sorts then [a;b] else [b;a])) (Lists.helper name) in
    let i = lift ?first ?given ctx loc ~source:f ~label:name ~id ~arity (define ?join name parts kinds result) in
    Option.iter (fun p -> match ctx.lifted.codes with
      | `Assoc code :: rest -> ctx.lifted.codes <- `Assoc (code @ ["ensures",`Assoc ["name",`String p.fn.name; "span",span loc]]) :: rest
      | _ -> assert false) promise;
    i,ty in
  let i,_ = once ctx f ~also:(name :: match invariant with Some (_,(rule,_)) -> [rule] | None -> []) make in
  let read = function Source e -> pure ctx e | Given x -> x in
  let list = read parts.list in
  let kept = match Lists.starts loc name with
    | Some (_,first) -> Some first
    | None -> Option.map read parts.kept in
  let call list kept = call_inner ctx loc ty i (Option.to_list kept @ [list]) in
  let raised = node loc ty "raise" ["name",`String "Invalid_argument"] in
  let fresh () = reserve ctx in
  match name,kept with
  | "nth_opt",Some n ->
      (* The library raises this for a negative position. *)
      Pure_expr.local fresh loc "position" (fun pattern x ->
        let negative = Statements.(compare_ loc "<" x (number loc 0)) in
        Statements.bind_in loc pattern n (node loc ty "if" ["args",`List [negative;raised;call list (Some x)]]))
  | ("combine" | "map2"),Some other ->
      let bound name value k = Pure_expr.local ~ty:(Pure_expr.type_of value) fresh loc name (fun pattern x -> Statements.bind_in loc pattern value (k x)) in
      bound "list" list (fun a -> bound "other" other (fun b ->
        let compared = library ctx loc Pure_expr.integer_type f "compare_lengths" ([kinds.list;Option.get kinds.kept],Predef.type_int) [Given a;Given b] in
        let same = Statements.(compare_ loc "=" compared (number loc 0)) in
        node loc ty "if" ["args",`List [same;call a (Some b);raised]]))
  | _ -> call list kept

and list_body : 'a. ?join:_ -> context -> _ = fun ?(join=fun _ _ -> assert false) ctx loc name (parts : argument Lists.parts) (kinds : Types.type_expr Lists.parts) ~again ~list ~output ~kept subject ->
  let item = match list with `List [_;_;item] -> item | _ -> fail loc "expected a list" in
  let apply ty args = match parts.callback with
    | Some (Source f) when name = "insert" || name = "insert_new" -> in_front ctx f args
    | Some (Source f) -> apply ctx f ty args
    | _ -> fail loc "write the function here, as in (fun x -> ...), or use its name" in
  let same a b =
    let family = match kinds.kept with
      | Some ty when Data.ordered ty -> ["family",`String "int"]
      | Some ty -> (match Data.enumeration ctx.types ty with Some family -> ["family",`String family] | None -> [])
      | None -> [] in
    node loc Pure_expr.bool_type "primitive" (["name",`String "="; "args",`List [a;b]] @ family) in
  Lists.body ~reserve:(fun () -> reserve ctx) ~apply ~again ~same ~join loc name ~item ~list ~ty:output ~kept subject

(* The order that [f] stands for, also by the name of a function before it. *)
and order_of ctx f =
  let is id (other,_) = Ident.same id other in
  match Orders.read f,f.exp_desc with
  | None,Texp_ident {path=Pident id;_} ->
      (match List.find_opt (is id) ctx.locals with
       | Some (_,binding) -> Orders.read binding.vb_expr
       | None -> Option.bind (List.find_opt (fun fn -> Ident.same fn.id id) ctx.functions) (fun fn -> fn.order))
  | order,_ -> order

(* Can Vox say what [name] does with this order? *)
and check_order ctx ~element name f =
  let loc = f.exp_loc in
  let known ty =
    if Data.ordered ty then ()
    else match Types.get_desc ty with
      | Tvar _ | Tunivar _ -> fail loc "write the type of the elements, as in (l : int list), because compare also accepts other types"
      | _ -> fail loc "sort by an integer or a character, because Vox can't compare other values yet" in
  match order_of ctx f with
  | Some (Whole _) -> known element
  | Some (Key {left;_}) ->
      known left.exp_type;
      if name <> "stable_sort" then fail loc "use List.stable_sort, because List.%s doesn't promise what happens to two elements that are equal here" name
  | None -> fail loc "sort with compare here, as in (fun a b -> compare a.size b.size), because Vox has to know that it is an order"

(* Whether an element may be in front of another. *)
and in_front ctx f args =
  let loc = f.exp_loc in
  let test a b = Lists.compare_ loc "<=" a b in
  match order_of ctx f,args with
  | Some (Whole First),[a;b] -> test a b
  | Some (Whole Second),[a;b] -> test b a
  | Some (Key {params;left;right}),_ ->
      let patterns = List.map (fun p -> pattern ctx (argument ~top:true p)) params in
      List.fold_right2 (fun pat value body -> node loc Pure_expr.bool_type "let" ["pattern",pat; "value",value; "body",body])
        patterns args (test (pure ctx left) (pure ctx right))
  | _ -> invalid_arg "Pure_term.in_front"

and matching ?(last=expression) ctx loc ty of_type subject cases =
  if List.exists (fun (p,_,_) -> Constant_match.tested p) cases then
    let of_type = of_type () in
    Pure_expr.local ~ty:of_type (fun () -> reserve ctx) loc "subject" (fun pat x ->
      node loc ty "let" ["pattern",pat; "value",subject; "body",chain ~last ctx loc of_type ty x cases])
  else node loc ty "match" ["subject",subject;
         "cases",`List (List.concat_map (fun (p,guard,rhs) -> clauses ~last ctx p guard rhs) cases)]

and chain ?(last=expression) ctx loc of_type result subject cases =
  (* An alias stands for the whole value, so it binds the subject too. *)
  let name (p : pattern) = match p.pat_desc with
    | Tpat_alias {id;_} -> bind_variable ctx loc of_type id
    | _ -> pattern ctx p in
  Constant_match.chain ~reserve:(fun () -> reserve ctx) ~name ~read:(pure ctx)
    ~last:(fun e -> Statements.fork ctx (fun ctx -> last ctx e))
    loc of_type result subject cases

(* If the guard fails, OxCaml goes on with the next case, and not with another alternative of
   this one. That is the same only if the alternatives don't bind anything. *)
and clauses ?(last=expression) ctx (p : pattern) guard rhs =
  let split = match guard with
    | Some _ when pat_bound_idents p <> [] -> [p]
    | _ -> Constant_match.alternatives p in
  List.map (fun p -> clause ~last ctx p guard rhs) split

and clause ~last ctx p guard rhs =
  ctx.tests <- Some [];
  let pat = pattern ctx p in
  let tests = List.rev (Option.get ctx.tests) in
  ctx.tests <- None;
  let both a b = node p.pat_loc Pure_expr.bool_type "primitive" ["name",`String "&&"; "args",`List [a;b]] in
  let guard = match tests @ Option.to_list (Option.map (pure ctx) guard) with
    | [] -> []
    | first :: rest -> ["guard",List.fold_left both first rest] in
  `Assoc (["pattern",pat; "body",Statements.fork ctx (fun ctx -> last ctx rhs)] @ guard)

and branch ctx c =
  if c.c_cont <> None then fail c.c_lhs.pat_loc "expected a plain case";
  clauses ctx c.c_lhs c.c_guard c.c_rhs
