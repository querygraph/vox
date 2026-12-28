(* What the reader knows while it reads one function, and what variables, patterns and names of
   the source mean there. *)
open Typedtree
open Frontend
module Data = Pure_types

type fn = {
  id : Ident.t; uid : string; name : string; arity : int;
  order : Orders.t option;  (* If a list can be sorted by it. *)
}

(* A recursive function inside another one becomes a function of its own. What it uses from
   [outside] comes in front of its parameters. *)
type inner = { fn : fn; outside : (Ident.t * Types.type_expr) list }
type lifted = {
  mutable codes : Reader_json.t list;  (* The latest first. *)
  mutable known : inner list;
  mutable taken : string list;  (* Every name at the top level. *)
  (* What follows a loop is read once for every way out of it, but its functions are made once. This
     has the source of each one, what is known about it there and the type of its answer. *)
  mutable made : (expression * string list * (inner * Reader_json.t)) list;
  (* By the source and a name, what a function uses from outside and the variables that it adds.
     Both stay the same when it is read again. *)
  mutable outsides : (expression * string * (Ident.t * Types.type_expr) list) list;
  mutable own : (expression * string * Ident.t) list;
}

(* The rules of the function at the top level, for a loop inside it. Each is a predicate and the
   place that names it. *)
type rules = {
  keeps : (string * Reader_json.t) option;  (* The invariant. *)
  accepts : (string * Reader_json.t) option;  (* What the function requires. *)
  answers : (string * Reader_json.t) option;  (* What it ensures. *)
  givens : (Ident.t * Types.type_expr) list;  (* Its parameters. *)
  mutable used : Location.t option;  (* The loop that has the invariant. *)
}

type ids = (Ident.t * Types.type_expr) list

(* Something that is true here, [about] variables that keep their values. *)
type 'context fact = {
  key : string;  (* No two facts have the same. *)
  about : ids;
  at : Reader_json.t option;  (* The place that names it, for a rule. *)
  holds : 'context -> (Ident.t -> Reader_json.t) -> Reader_json.t;  (* With a way to read a variable. *)
}

type context = {
  types : Data.scope;
  functions : fn list;
  providers : string list;
  cell : (Ident.t * int) option;
  mutable slots : (Ident.t * int) list;
  mutable next_slot : int;
  mutable locals : (Ident.t * value_binding) list;  (* The functions that are defined inside this one. *)
  mutable copies : int;  (* How often one of these was written out. *)
  mutable tests : Reader_json.t list option;  (* What the constants in the pattern of a case ask, the latest first. *)
  wraps : Parsetree.attribute list ref;
  owner : string;  (* The name of this function. *)
  enclosing : context option;  (* Where a lifted function comes from. *)
  mutable captured : (Ident.t * int * Types.type_expr) list;  (* What it uses from there, the latest first. *)
  lifted : lifted;
  mutable rules : rules option;
  mutable cells : (Ident.t * Types.type_expr) list;  (* The references that it makes. Their slots change. *)
  mutable constants : (int * int) list;  (* The slots of references with a value that is a constant. *)
  mutable facts : context fact list;
  mutable final : expression list;  (* The loops that nothing but the answer follows. *)
}

(* Read something in a way that may not apply. A failed attempt leaves nothing behind. *)
let attempt ctx read =
  let {slots;next_slot;locals;copies;tests;captured;cells;constants;facts;rules;final;_} = ctx in
  let used = Option.bind rules (fun v -> v.used) in
  let {codes;known;taken;made;_} = ctx.lifted and wraps = !(ctx.wraps) in
  try Some (read ()) with Failure _ ->
    ctx.slots <- slots; ctx.next_slot <- next_slot; ctx.locals <- locals; ctx.copies <- copies; ctx.tests <- tests;
    ctx.captured <- captured; ctx.cells <- cells; ctx.constants <- constants; ctx.facts <- facts; ctx.final <- final; ctx.rules <- rules;
    Option.iter (fun v -> v.used <- used) rules;
    ctx.lifted.codes <- codes; ctx.lifted.known <- known; ctx.lifted.taken <- taken; ctx.lifted.made <- made; ctx.wraps := wraps;
    None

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
     "+",2; "-",2; "*",2; "/",2; "mod",2; "~-",1; "^",2; "Iarray.length",1; "Iarray.get",2] @
  List.concat_map helper ["min",2; "max",2; "abs",1; "succ",1; "pred",1] @
  List.map (fun name -> Frontend.path ["Iarray";name], "traversal", name, 2)
    (["init"; "map"; "mapi"] @ Traversal.searches) @
  List.map (fun (name,op,shared,n) -> Frontend.path ["String";name], op, shared, n)
    ["cat","primitive","^",2; "sub","primitive","String.sub",3;
     "starts_with","primitive","String.starts_with",2; "ends_with","primitive","String.ends_with",2; "length","primitive","Iarray.length",1; "get","primitive","Iarray.get",2; "equal","primitive","=",2;
     "for_all","traversal","for_all",2; "exists","traversal","exists",2; "fold_left","traversal","fold_left",3;
     "init","traversal","init",2; "map","traversal","map",2; "mapi","traversal","mapi",2;
     "make","traversal","make",2; "contains","traversal","contains",2; "index_opt","traversal","index_opt",2] @
  List.map (fun name -> Frontend.path ["Char";name], "character_call", name, 1) ["chr"; "lowercase_ascii"; "uppercase_ascii"] @
  List.map (fun name -> Frontend.path [name;"equal"], "primitive", "=", 2) ["Int"; "Char"; "Bool"] @
  List.map (fun (unit_name,name,tag,n) -> Frontend.path [unit_name;name], "constructor", tag, n)
    ["Option","some","Some",1; "Result","ok","Ok",1; "Result","error","Error",1; "List","cons","::",2] @
  List.concat_map (fun name -> [Frontend.path [name], "part", name, 1; Frontend.path ["Pair";name], "part", name, 1]) ["fst"; "snd"] @
  [Frontend.path ["Int";"compare"], "integer_call", "compare", 2;
   Frontend.path ["Char";"compare"], "integer_call", "difference", 2;
   Frontend.path ["compare"], "integer_call", "compare", 2;
   Frontend.path ["Bool";"to_int"], "integer_call", "to_int", 1;
   Frontend.path ["Bool";"not"], "primitive", "not", 1;
   Frontend.path ["Fun";"id"], "identity", "id", 1;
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

let current ctx loc (id,ty) =
  node loc (Data.read ctx.types loc ty) "var" ["slot",`Int (Option.get (variable ctx ty (Path.Pident id)))]

let inner ctx id = List.find_opt (fun i -> Ident.same id i.fn.id) ctx.lifted.known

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

(* A function of [Fun] that makes a new function from its first argument. *)
let adapter f =
  match f.exp_desc with
  | Texp_ident {path=p;_} -> List.find_opt (fun name -> Path.same p (path ["Fun";name])) ["negate"; "flip"; "const"]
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
