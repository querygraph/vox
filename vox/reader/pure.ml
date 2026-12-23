(* Read a whole, pure compilation unit without knowing any client names.
   Only assigned slots, declared functions and a short list of resolved
   primitives survive the compiler boundary. *)
open Typedtree
open Frontend
module Data = Pure_types

type fn = { id : Ident.t; uid : string; name : string; arity : int }

(* A recursive function inside another one becomes a function of its own. What it uses from
   [outside] comes in front of its parameters. *)
type inner = { fn : fn; outside : (Ident.t * Types.type_expr) list }
type lifted = {
  mutable codes : Reader_json.t list;  (* The latest first. *)
  mutable known : inner list;
  mutable taken : string list;  (* Every name at the top level. *)
}

(* The invariant of a fold over a list, from the function around it. *)
type invariant = {
  keeps : string * Reader_json.t;  (* A predicate and the place that names it. *)
  accepts : string option;  (* What the function around it requires. *)
  givens : (Ident.t * Types.type_expr) list;  (* The parameters of that function. *)
  mutable used : bool;
}

type context = {
  types : Data.scope;
  functions : fn list;
  providers : string list;
  cell : (Ident.t * int) option;
  mutable slots : (Ident.t * int) list;
  mutable next_slot : int;
  mutable locals : (Ident.t * expression) list;  (* The functions that are defined inside this one. *)
  mutable copies : int;  (* How often one of these was written out. *)
  mutable tests : Reader_json.t list option;  (* What the constants in the pattern of a case ask, the latest first. *)
  wraps : Parsetree.attribute list ref;
  owner : string;  (* The name of this function. *)
  enclosing : context option;  (* Where a lifted function comes from. *)
  mutable captured : (Ident.t * int * Types.type_expr) list;  (* What it uses from there, the latest first. *)
  lifted : lifted;
  invariant : invariant option;
}

(* Source identifiers come from a saved typed tree. Reserve slots for
   synthetic bindings without ever inventing an Ident.t that might
   compare equal to an identifier in that tree. *)
let reserve ctx =
  let n = ctx.next_slot in
  ctx.next_slot <- n + 1;
  n

let lookup_slot ctx id =
  let captured = List.map (fun (id,n,_) -> id,n) ctx.captured in
  List.find_map (fun (other,n) ->
    if Ident.same id other then Some n else None) (ctx.slots @ captured)

let capture ctx id ty =
  let n = reserve ctx in
  ctx.captured <- (id,n,ty) :: ctx.captured;
  n

let node = Pure_expr.node

let annotations extras =
  List.iter (function
    | (Texp_constraint _ | Texp_inspected_type _),_,_ -> ()
    | _,loc,_ -> fail loc "unsupported annotation on pure expression") extras

(* All alternatives of an or-pattern bind the same compiler
   identifiers. Keep a slot per identifier, independent of its
   position in the pattern. Spelling cannot establish this. *)
let bind_variable ctx loc ty id =
  let index = match lookup_slot ctx id with
    | Some i -> i
    | None ->
        let i = reserve ctx in
        ctx.slots <- (id,i) :: ctx.slots;
        i in
  node loc ty "bind" ["slot",`Int index; "name",`String (Ident.name id)]

let rec pattern ctx (p : pattern) =
  List.iter (function
    | (Tpat_constraint _ | Tpat_inspected_type _),_,_ -> ()
    | Tpat_open (path,_,_),_,_ when Data.library ctx.providers path -> ()
    | _,loc,_ -> fail loc "unsupported pattern annotation") p.pat_extra;
  let loc = p.pat_loc in
  let item = node loc (Data.read ~callback:true ctx.types loc p.pat_type) in
  let read = pattern ctx in
  let bind id = bind_variable ctx loc (Data.read ~callback:true ctx.types loc p.pat_type) id in
  match p.pat_desc with
  | Tpat_constant _ | Tpat_or _ when Constant_match.tested p ->
      let tests = match ctx.tests with
        | Some tests -> tests
        | None -> fail loc "bind this part to a variable and test it in a guard" in
      let ty = Data.read ctx.types loc p.pat_type in
      Pure_expr.local ~ty (fun () -> reserve ctx) loc "part" (fun pat x ->
        let test = Constant_match.(test (fun () -> reserve ctx) loc ty x (constants p)) in
        ctx.tests <- Some (test :: tests);
        pat)
  | Tpat_any -> item "any" []
  | Tpat_var {id;_} -> bind id
  | Tpat_alias {pattern;id;_} ->
      let part = read pattern in
      item "alias" ["pattern",part; "binder",bind id]
  | Tpat_or (left,right,None) ->
      (* A constant on one side asks nothing about the other. *)
      let tests = ctx.tests in
      ctx.tests <- None;
      let first = read left in
      let pat = item "or" ["left",first; "right",read right] in
      ctx.tests <- tests;
      pat
  | Tpat_tuple xs ->
      item "tuple" ["args",`List (List.map read (Protocol.unlabelled loc xs))]
  | Tpat_record (fields,_,_) ->
      let some_label = match fields with (_,l,_) :: _ -> l | [] -> fail loc "expected a field" in
      let f = Data.record_family ctx.types loc p.pat_type some_label in
      let args = Array.make (List.length f.labels) None in
      List.iter (fun (_,label,sub) ->
        let i = Data.label f loc label in
        if Option.is_some args.(i) then fail loc "repeated field in record pattern";
        args.(i) <- Some (read sub)) fields;
      let arg = function
        | Some pat -> pat
        | None -> `Assoc ["op",`String "any"; "span",span loc] in
      item "construct" (("args",`List (List.map arg (Array.to_list args))) :: Data.shape f)
  | Tpat_construct (_,desc,_,args,None) ->
      let fields = List.map (fun (_,p) -> read p) args in
      item "construct" (Data.constructor ctx.types loc desc fields)
  | _ -> fail loc "expected a variable, wildcard, product or constructor pattern"

let primitives =
  let builtin (name,n) =
    Frontend.path (String.split_on_char '.' name), "primitive", name, n in
  let helper (name,n) =
    [Frontend.path [name], "integer_call", name, n;
     Frontend.path ["Int";name], "integer_call", name, n] in
  List.map builtin
    ["not",1; "&&",2; "||",2; "=",2; "<>",2; "<",2; "<=",2; ">",2; ">=",2;
     "+",2; "-",2; "*",2; "/",2; "mod",2; "~-",1; "Iarray.length",1; "Iarray.get",2] @
  List.concat_map helper ["min",2; "max",2; "abs",1; "succ",1; "pred",1] @
  List.map (fun name -> Frontend.path ["Iarray";name], "traversal", name, 2)
    (["init"; "map"; "mapi"] @ Traversal.searches) @
  List.map (fun (name,op,shared,n) -> Frontend.path ["String";name], op, shared, n)
    ["length","primitive","Iarray.length",1; "get","primitive","Iarray.get",2; "equal","primitive","=",2;
     "for_all","traversal","for_all",2; "exists","traversal","exists",2; "fold_left","traversal","fold_left",3] @
  List.map (fun name -> Frontend.path [name;"equal"], "primitive", "=", 2) ["Int"; "Char"; "Bool"] @
  List.map (fun (unit_name,name,tag) -> Frontend.path [unit_name;name], "constructor", tag, 1)
    ["Option","some","Some"; "Result","ok","Ok"; "Result","error","Error"] @
  [Frontend.path ["Int";"compare"], "integer_call", "compare", 2;
   Frontend.path ["Char";"code"], "primitive", "Char.code", 1;
   Frontend.path ["Iarray";"fold_left"], "traversal", "fold_left", 3]

let callee ctx loc path uid count =
  let arity name expected =
    if count <> expected then fail loc "expected %d arguments to %s" expected name in
  match List.find_opt (fun fn -> Path.same path (Path.Pident fn.id)) ctx.functions with
  | Some fn -> arity fn.name fn.arity; "call",fn.name,["uid",`String fn.uid]
  | None ->
      match List.find_opt (fun (p,_,_,_) -> Path.same path p) primitives with
      | Some (_,op,name,n) -> arity name n; op,name,[]
      | None ->
          let from base unit_name =
            Path.same base (Path.Pident (Ident.create_persistent unit_name)) in
          match path with
          | Path.Pdot (base,name) when List.exists (from base) ctx.providers ->
              let unit_name = List.find (from base) ctx.providers in
              "import",name,["unit",`String unit_name;
                             "uid",`String (Format.asprintf "%a" Shape.Uid.print uid)]
          | _ -> fail loc "unsupported callee %s in a pure module" (Path.name path)

(* [ty] is the type of the variable, for one that belongs to an enclosing function. *)
let variable ctx ty path =
  let rec visible ctx id =
    lookup_slot ctx id <> None || Option.fold ~none:false ~some:(fun outer -> visible outer id) ctx.enclosing in
  match path,ctx.enclosing with
  | Path.Pident id,outer ->
      begin match lookup_slot ctx id,outer with
      | None,Some outer when visible outer id -> Some (capture ctx id ty)
      | found,_ -> found
      end
  | _ -> None

(* The function at the top level that all of this is written in. *)
let rec root ctx = match ctx.enclosing with Some outer -> root outer | None -> ctx.owner

let inner ctx id = List.find_opt (fun i -> Ident.same id i.fn.id) ctx.lifted.known

(* Call a lifted function, with what it needs from here. *)
let call_inner ctx loc ty { fn; outside } args =
  let held (id,ty) =
    let slot = Option.get (variable ctx ty (Path.Pident id)) in
    node loc (Data.read ~callback:true ctx.types loc ty) "var" ["slot",`Int slot] in
  node loc ty "call" ["name",`String fn.name; "args",`List (List.map held outside @ args); "uid",`String fn.uid]

(* The types of the parameters of a function, and of its answer. *)
let rec arrows ty =
  match Types.get_desc ty with
  | Tarrow (_,a,b,_) ->
      let a = match Types.get_desc a with Tpoly (a,[]) -> a | _ -> a in
      let parameters,result = arrows b in
      a :: parameters,result
  | _ -> [],ty

(* An argument is an expression of the source, or one that was already read. *)
type argument = Source of expression | Given of Reader_json.t

let listed f =
  match f.exp_desc with
  | Texp_ident {path;_} -> Lists.find path
  | _ -> None

let argument ?(top=false) p = match p.fp_arg_label,p.fp_kind,p.fp_partial with
  | (Types.Labelled _ | Optional _),Tparam_pat pat,Total when top -> pat
  | Types.Nolabel,Tparam_pat pat,Total -> pat
  | _ -> fail p.fp_loc "expected a total, positional function parameter"

let rec product_pattern (p : pattern) =
  match p.pat_desc with
  | Tpat_var _ | Tpat_any -> true
  | Tpat_tuple fields -> List.for_all (fun (_,p) -> product_pattern p) fields
  | Tpat_record (fields,_,_) -> List.for_all (fun (_,_,p) -> product_pattern p) fields
  | Tpat_alias {pattern;_} -> product_pattern pattern
  | _ -> false

let choice p =
  List.find_map (fun (unit_name,names) ->
    Option.map (fun (name,_) -> unit_name,name)
      (List.find_opt (fun (name,_) -> Path.same p (path [unit_name;name])) names)) Choices.functions

let comparisons = ["="; "<>"; "<"; "<="; ">"; ">="]
let longest_unfolding = 200

(* The arguments of a full call, in the order of the parameters. *)
let given loc args =
  List.map (function _,Arg (a,_) -> a | _ -> fail loc "supply every argument here") args

(* It makes no difference when such a value is evaluated. *)
let simple e =
  match e.exp_desc with
  | Texp_constant _ | Texp_ident _ -> true
  | _ -> false

let integer_constant p key =
  Path.same p (path [key]) || Path.same p (path ["Int";key])

let plain c =
  if c.c_cont <> None then fail c.c_lhs.pat_loc "expected a plain case";
  c.c_lhs,c.c_guard,c.c_rhs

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
    | Some list,kept when name <> "rev" && own list && kept <> Some None ->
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

let definition lifted wraps providers families functions flag binding =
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
    | _ -> fail loc "expected a function definition for %s, or a constant such as 100" name in
  let uid = Format.asprintf "%a" Shape.Uid.print uid in
  let fn = {name; id; uid; arity=Typedtree.function_arity params body} in
  let types = Data.scope ~providers families in
  let invariant =
    let rule key = List.find_map (fun (a : Parsetree.attribute) -> match a.attr_payload with
      | PStr [{pstr_desc=Pstr_eval ({pexp_desc=Pexp_ident {txt=Lident name;_};_},[]);_}] when a.attr_name.txt = key ->
          Some (name,span a.attr_loc)
      | _ -> None) binding.vb_attributes in
    let named p = match argument ~top:true p with
      | {pat_desc=Tpat_var {id;_};pat_type;_} -> Some (id,pat_type)
      | _ -> None in
    let givens = if List.exists (fun p -> default p <> None) params then [] else List.filter_map named params in
    if List.compare_lengths givens params <> 0 then None
    else Option.map (fun keeps -> {keeps; accepts=Option.map fst (rule "vox.requires"); givens; used=false}) (rule "vox.invariant") in
  let ctx = {types; providers; cell=None; wraps; slots=[]; next_slot=0; tests=None; locals=[]; copies=0; owner=name; enclosing=None; captured=[]; lifted; invariant;
             functions=(if recursive then fn :: functions else functions)} in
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
          | Some init -> Counter.capture ~reserve ~annotations ~read ~scope e init
          | None ->
              match Fill.allocation e with
              | Some init -> Fill.capture ~reserve ~annotations ~read ~scope ~output e init
              | None -> read e in
        ["body",List.fold_right (fun fill body -> fill output body) fills body]
    | Tfunction_cases _ when fills <> [] -> fail loc "use fun and match in a function with a default"
    | Tfunction_cases {fc_cases;_} ->
        ["cases",`List (List.concat_map (branch ctx) fc_cases)] in
  let requests = Markers.request ~interface:false binding.vb_attributes in
  let kept = Option.fold ~none:false ~some:(fun v -> v.used) invariant in
  let requests = List.filter (fun (key,_) -> not (kept && key = "invariant")) requests in
  fn, `Assoc (["kind",`String "function"; "name",`String name;
               "uid",`String uid;
               "span",span loc; "recursive",`Bool recursive;
               "arity",`Int (Data.arity types); "inputs",`List inputs; "output",output;
               "params",`List patterns] @ labels @ optional @ requests @ code)

let inspect ~providers ~request ~interface source structure =
  let items,(selected,omitted),coverage,keep = Focus.select ~request ~interface structure.str_items in
  let attributes = List.concat_map (fun item -> match item.str_desc with
    | Tstr_value (_,[binding]) -> binding.vb_attributes
    | _ -> []) items in
  let wraps = ref [] in
  let name item = match item.str_desc with
    | Tstr_value (_,bindings) -> List.concat_map (fun b -> List.map Ident.name (pat_bound_idents b.vb_pat)) bindings
    | _ -> [] in
  let lifted = {codes=[]; known=[]; taken=List.concat_map name structure.str_items} in
  let rec read families functions = function
    | [] -> []
    | item :: rest ->
        match item.str_desc with
        | Tstr_type (_,ds) ->
            let families,codes = Data.declarations ~providers families ds in
            codes @ read families functions rest
        | Tstr_open {open_expr;_} when Data.opens providers open_expr -> read families functions rest
        | Tstr_value (flag,[binding]) ->
            let fn,code = definition lifted wraps providers families functions flag binding in
            let inside = List.rev lifted.codes in
            lifted.codes <- [];
            inside @ code :: read families (fn :: functions) rest
        | _ -> fail item.str_loc "expected a type or one function per declaration" in
  let declarations = read Data.builtins [] items in
  if declarations = [] then failwith "expected at least one type or function";
  Markers.check ~omitted ~interface:false source (selected @ attributes @ !wraps);
  ("declarations",`List declarations) :: coverage,keep
