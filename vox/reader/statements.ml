(* References and loops, read as the values that they compute.

   A reference that a function makes for itself is a variable that gets a new value at each
   assignment. A loop is a function that calls itself with the values that change in it. When its
   test fails, that function goes on with what follows the loop, so the rest of the program knows
   that the test failed. *)
open Typedtree
open Frontend
open Pure_context
open Lifted

let store = path [":="]
let steps = [path ["incr"],"+"; path ["decr"],"-"]

(* {1 What a statement changes} *)

let search visit e =
  let default = Tast_iterator.default_iterator in
  let it = {default with expr=(fun it e -> visit e; default.expr it e)} in
  it.expr it e

(* The references of this function that [e] assigns, in a fixed order. *)
let assigned ctx e =
  if ctx.cells = [] then []
  else begin
    let found = ref [] in
    let visit e = match e.exp_desc with
      | Texp_apply ({exp_desc=Texp_ident {path=p;_};_},(_,Arg ({exp_desc=Texp_ident {path=Pident id;_};_},_)) :: _,_,_,_,_)
        when List.exists (Path.same p) (store :: List.map fst steps) -> found := id :: !found
      | _ -> () in
    search visit e;
    List.rev (List.filter (fun (id,_) -> List.exists (Ident.same id) !found) ctx.cells)
  end

(* Does [e] only count [id] up, or only down? *)
let direction e id =
  let ups = ref 0 and downs = ref 0 and others = ref 0 in
  let read x = match x.exp_desc with
    | Texp_apply ({exp_desc=Texp_ident {path=p;_};_},[_,Arg (cell,_)],_,_,_,_) -> Path.same p (path ["!"]) && matches id cell
    | _ -> false in
  let visit e = match e.exp_desc with
    | Texp_apply ({exp_desc=Texp_ident {path=p;_};_},(_,Arg (cell,_)) :: rest,_,_,_,_) when matches id cell ->
        let step = match List.find_opt (fun (step,_) -> Path.same p step) steps,rest with
          | Some (_,op),_ -> op
          | None,[_,Arg ({exp_desc=Texp_apply ({exp_desc=Texp_ident {path=q;_};_},[_,Arg (x,_);_,Arg ({exp_desc=Texp_constant (Const_int n);_},_)],_,_,_,_);_},_)]
            when read x && n >= 0 -> Path.last q
          | _ -> "" in
        if Path.same p store || step <> "" then incr (match step with "+" -> ups | "-" -> downs | _ -> others)
    | _ -> () in
  search visit e;
  match !ups,!downs,!others with
  | _,0,0 -> Some ">="
  | 0,_,0 -> Some "<="
  | _ -> None

let iterators =
  List.concat_map (fun unit_name -> [path [unit_name;"iter"],unit_name; path [unit_name;"iteri"],unit_name]) ["Iarray"; "String"]
  @ [path ["List";"iter"],"List"]

let is_loop e = match e.exp_desc with
  | Texp_while _ | Texp_for _ -> true
  | Texp_apply ({exp_desc=Texp_ident {path=p;_};_},[_;_],_,_,_,_) -> List.exists (fun (iter,_) -> Path.same p iter) iterators
  | _ -> false

let loops e =
  let found = ref false in
  search (fun e -> if is_loop e then found := true) e;
  !found

(* The loops that are followed by the answer of the function. *)
let rec final e =
  match e.exp_desc with
  | Texp_sequence (first,_,next) -> List.filter is_loop [first] @ final next
  | Texp_let (_,_,next) | Texp_open (_,next) -> final next
  | Texp_ifthenelse (_,yes,Some no) -> final yes @ final no
  | Texp_match (_,_,cases,_,_) -> List.concat_map (fun c -> final c.c_rhs) cases
  | _ -> []

(* {1 The values of references} *)

(* No branch sees what another one assigns or makes. *)
let fork ctx read =
  let slots = ctx.slots and cells = ctx.cells and facts = ctx.facts in
  let result = read ctx in
  ctx.slots <- slots;
  ctx.facts <- facts;
  ctx.cells <- cells;
  result

let type_of : Reader_json.t -> Reader_json.t = function
  | `Assoc fields -> List.assoc "type" fields
  | _ -> invalid_arg "Statements.type_of"

let bind_in loc pattern value body =
  node loc (type_of body) "let" ["pattern",pattern; "value",value; "body",body]

(* A new variable for the reference [id]. *)
let renew ctx loc (id,ty) =
  let slot = reserve ctx in
  ctx.slots <- (id,slot) :: ctx.slots;
  node loc (Data.read ctx.types loc ty) "bind" ["slot",`Int slot; "name",`String (Ident.name id)]

(* The values of some references, as one. *)
let state ctx loc cells =
  match List.map (current ctx loc) cells with
  | [] -> node loc Pure_expr.bool_type "construct" ["family",`String "bool"; "name",`String "true"; "args",`List []]
  | [x] -> x
  | xs -> node loc (`List (`String "tuple" :: List.map type_of xs)) "tuple" ["args",`List xs]

(* Go on after a statement that gave this state. *)
let resume ctx loc cells value next =
  let pattern = match List.map (renew ctx loc) cells with
    | [] -> node loc (type_of value) "any" []
    | [x] -> x
    | xs -> node loc (type_of value) "tuple" ["args",`List xs] in
  bind_in loc pattern value (next ctx)

let remember ctx id value =
  match value,lookup_slot ctx id with
  | `Assoc fields,Some slot when List.assoc "op" fields = `String "integer" ->
      (match List.assoc "value" fields with `Int n -> ctx.constants <- (slot,n) :: ctx.constants | _ -> ())
  | _ -> ()

let create ctx loc id ty value next =
  let pattern = renew ctx loc (id,ty) in
  remember ctx id value;
  ctx.cells <- (id,ty) :: ctx.cells;
  bind_in loc pattern value (next ctx)

(* The same value in every round, and as easy to compute as to keep. *)
let rec steady e =
  match e.exp_desc with
  | Texp_constant _ | Texp_ident {path=Pident _;_} -> true
  | Texp_apply ({exp_desc=Texp_ident {path=p;_};_},args,_,_,_,_) ->
      List.exists (Path.same p) [path ["+"]; path ["-"]; path ["Iarray";"length"]; path ["String";"length"]]
      && e.exp_attributes = []
      && List.for_all (function _,Arg (a,_) -> steady a | _ -> false) args
  | _ -> false

(* {1 Statements} *)

type next = context -> Reader_json.t

(* [read] reads an expression that assigns nothing. [bind] reads the definition in front of an
   expression and [cases] a match, with another way to read what comes after it. *)
type reader = {
  read : context -> expression -> Reader_json.t;
  pattern : context -> pattern -> Reader_json.t;
  bind : context -> expression -> (context -> expression -> Reader_json.t) -> Reader_json.t;
  cases : context -> expression -> Reader_json.t -> (context -> expression -> Reader_json.t) -> Reader_json.t;
}

let number loc n = Pure_expr.int loc "integer" ["value",`Int n]
let arithmetic loc op a b = Pure_expr.int loc "primitive" ["name",`String op; "args",`List [a;b]]
let compare_ loc op a b =
  node loc Pure_expr.bool_type "primitive" ["name",`String op; "family",`String "int"; "args",`List [a;b]]

(* A loop has a [body] for each round. *)
type shape =
  | While of { test : expression; body : body }
  | Count of { index : Ident.t; first : bound; last : bound; up : bool; body : body }
  | Each of { list : expression; item : Types.type_expr; body : context -> Reader_json.t -> body }

and body = { source : expression; run : context -> next -> Reader_json.t }

(* A [steady] bound is read again in each round. *)
and bound = { value : context -> Reader_json.t; steady : bool; simple : Facts.value option }

let rec run r ctx e (next : next) =
  annotations e.exp_extra;
  let loc = e.exp_loc in
  let set dest value =
    let id = match dest.exp_desc with
      | Texp_ident {path=Pident id;_} -> id
      | _ -> fail dest.exp_loc "assign to a reference by its name" in
    match List.find_opt (fun (other,_) -> Ident.same id other) ctx.cells with
    | None -> fail dest.exp_loc "assign to %s only in the function that makes it, and not in one inside it" (Ident.name id)
    | Some cell ->
        let value = value (current ctx loc cell) in
        resume ctx loc [cell] value (fun ctx -> remember ctx id value; next ctx) in
  let join branches =
    let cells = assigned ctx e in
    let ty = type_of (fork ctx (fun ctx -> state ctx loc cells)) in
    let last ?(facts=[]) ctx e = fork ctx (fun ctx -> Facts.add ctx facts; run r ctx e (fun ctx -> state ctx loc cells)) in
    resume ctx loc cells (branches cells ty last) next in
  match e.exp_desc with
  | _ when is_loop e -> loop r ctx e (shape r ctx e) next
  | Texp_construct (_,{cstr_name="()";_},_,[],_) -> next ctx
  | Texp_apply ({exp_desc=Texp_ident {path=p;_};exp_extra;_},[Nolabel,Arg (dest,_);Nolabel,Arg (value,_)],_,_,_,_) when Path.same p store ->
      annotations exp_extra;
      set dest (fun _ -> r.read ctx value)
  | Texp_apply ({exp_desc=Texp_ident {path=p;_};exp_extra;_},[Nolabel,Arg (dest,_)],_,_,_,_)
    when List.exists (fun (step,_) -> Path.same p step) steps ->
      annotations exp_extra;
      let _,op = List.find (fun (step,_) -> Path.same p step) steps in
      set dest (fun old -> arithmetic loc op old (number loc 1))
  | Texp_assert ({exp_desc=Texp_construct (_,{cstr_name="false";_},_,[],_);_},_) -> stop (r.read ctx e) (next ctx)
  | Texp_assert (test,_) ->
      let known = Facts.tested ~read:r.read ctx test true in
      let test = r.read ctx test in
      Facts.add ctx known;
      let body = next ctx in
      node loc (type_of body) "assert" ["check",span loc; "args",`List [test;body]]
  | Texp_sequence (first,_,second) -> run r ctx first (fun ctx -> run r ctx second next)
  | Texp_ifthenelse (test,yes,no) ->
      let known = Facts.tested ~read:r.read ctx test in
      let test = r.read ctx test in
      join (fun cells ty last ->
        let yes = last ~facts:(known true) ctx yes in
        let no = match no with Some no -> last ~facts:(known false) ctx no | None -> state ctx loc cells in
        node loc ty "if" ["args",`List [test;yes;no]])
  | Texp_match _ -> join (fun _ ty last -> r.cases ctx e ty (fun ctx e -> last ctx e))
  | Texp_let _ | Texp_open _ -> r.bind ctx e (fun ctx e -> run r ctx e next)
  | Texp_apply _ ->
      begin match r.read ctx e with
      | `Assoc fields as raised when List.assoc "op" fields = `String "raise" || List.assoc "op" fields = `String "invalid_arg" ->
          stop raised (next ctx)
      | _ -> fail loc "this call changes nothing here. Expected an assignment, a condition or a loop"
      end
  | _ -> fail loc "expected an assignment, a condition or a loop"

(* Nothing gets past an exception, so only the type of the rest matters. *)
and stop raised rest : Reader_json.t =
  match raised with
  | `Assoc fields -> `Assoc (("type",type_of rest) :: List.remove_assoc "type" fields)
  | _ -> invalid_arg "Statements.stop"

and shape r ctx e =
  let body source = {source; run=(fun ctx next -> run r ctx source next)} in
  match e.exp_desc with
  | Texp_while {wh_cond;wh_body;_} -> While {test=wh_cond; body=body wh_body}
  | Texp_for {for_id;for_from;for_to;for_dir;for_body;_} ->
      let bound e = {value=(fun ctx -> r.read ctx e); steady=steady e; simple=Facts.value ctx e} in
      Count {index=for_id; first=bound for_from; last=bound for_to; up=for_dir=Upto; body=body for_body}
  | Texp_apply ({exp_desc=Texp_ident {path=p;_};exp_extra;_},[_,Arg (f,_);_,Arg (over,_)],_,_,_,_) ->
      annotations exp_extra;
      annotations f.exp_extra;
      let _,unit_name = List.find (fun (iter,_) -> Path.same p iter) iterators in
      let params,source = match f.exp_desc with
        | Texp_function {params;body=Tfunction_body body;_} when List.compare_length_with params (if Path.last p = "iteri" then 2 else 1) = 0 ->
            List.map argument params,body
        | _ -> fail f.exp_loc "write the function here, as in (fun x -> ...)" in
      let item = List.nth params (List.length params - 1) in
      let given = List.fold_right (fun (p,value) next ctx ->
        let value = value ctx in
        let pattern = r.pattern ctx p in
        bind_in e.exp_loc pattern value (next ctx)) in
      if unit_name = "List" then
        Each {list=over; item=item.pat_type; body=(fun _ x -> {source; run=(fun ctx next ->
          given [item,(fun _ -> x)] (fun ctx -> run r ctx source next) ctx)})}
      else begin
        let loc = e.exp_loc in
        let id = own ctx e "position" in
        let simple = match Facts.variable_of ctx over with
          | Some list -> Some (Facts.Length (list,over.exp_type),-1)
          | None -> fail over.exp_loc "name this value before the loop" in
        let length ctx = Pure_expr.int loc "primitive" ["name",`String "Iarray.length"; "args",`List [r.read ctx over]] in
        let at ctx = current ctx loc (id,Predef.type_int) in
        let element ctx =
          node loc (Data.read ctx.types loc item.pat_type) "primitive" ["name",`String "Iarray.get"; "args",`List [r.read ctx over;at ctx]] in
        let values = List.combine params (if List.length params = 2 then [at;element] else [element]) in
        Count {index=id; up=true;
               first={value=(fun _ -> number loc 0); steady=true; simple=Some (Constant 0,0)};
               last={value=(fun ctx -> arithmetic loc "-" (length ctx) (number loc 1)); steady=true; simple};
               body={source; run=(fun ctx next -> given values (fun ctx -> run r ctx source next) ctx)}}
      end
  | _ -> invalid_arg "Statements.shape"

(* Make the loop [e] a function, and call it. *)
and loop r ctx e shape next =
  let loc = e.exp_loc in
  let cells = assigned ctx e in
  let integer = Predef.type_int in
  (* No variable of the source has a space in its name. *)
  let start = own ctx e "first index" and limit = own ctx e "last index" in
  let remaining = own ctx e "rest of the list" in
  (* What the function gets in front of the references. *)
  let leading = match shape with
    | While _ -> []
    | Count {index;_} -> [index,integer]
    | Each {list;_} -> [remaining,list.exp_type] in
  (* What the index begins with, as something that keeps its value. *)
  let beginning first : Facts.side = match first.simple with
    | Some ((Constant _ | Variable _ as side),0) -> side
    | _ -> Variable start in
  let outer = ctx and answer = ref (`Null : Reader_json.t) in
  let define ctx i =
    ctx.rules <- outer.rules;
    ctx.final <- outer.final;
    let around = ctx.facts in
    let inputs = List.map (fun (_,ty) -> Data.parameter ctx.types loc ty) (leading @ cells) in
    let patterns = List.map (renew ctx loc) (leading @ cells) in
    (* What follows the loop can assign the others too. *)
    ctx.cells <- outer.cells;
    let rest ctx =
      let rules = ctx.rules in
      ctx.rules <- outer.rules;
      let result = fork ctx (fun ctx -> ctx.facts <- around; next ctx) in
      ctx.rules <- rules;
      result in
    let otherwise = rest ctx in
    answer := type_of otherwise;
    let again first ctx = call_inner ctx loc !answer i (first @ List.map (current ctx loc) cells) in
    (* A loop inside this one can't call it, so it gives its values back. *)
    let round ?(facts=[]) body (follow : next) =
      ctx.rules <- Option.map (fun v -> {v with keeps=None; answers=None}) outer.rules;
      let result = fork ctx (fun ctx ->
        Facts.add ctx facts;
        if loops body.source then
          resume ctx loc cells (fork ctx (fun ctx -> body.run ctx (fun ctx -> state ctx loc cells))) follow
        else body.run ctx follow) in
      ctx.rules <- outer.rules;
      result in
    let choose test yes no = node loc !answer "if" ["args",`List [test;yes;no]] in
    let body = match shape with
      | While {test;body} ->
          let facts = Facts.tested ~read:r.read ctx test true in
          let test = r.read ctx test in
          choose test (round ~facts body (again [])) otherwise
      | Count {index;first;last;up;body} ->
          let least = if up then ">=" else "<=" and most = if up then "<=" else ">=" in
          let ending = if last.steady then last.simple else Some (Facts.Variable limit,0) in
          let facts = List.map (Facts.compared loc index)
            ((least,(beginning first,0)) :: List.map (fun value -> most,value) (Option.to_list ending)) in
          let i ctx = current ctx loc (index,integer) in
          let last ctx = if last.steady then last.value ctx else current ctx loc (limit,integer) in
          (* There may be no integer after the last one. *)
          let follow ctx =
            let further = again [arithmetic loc (if up then "+" else "-") (i ctx) (number loc 1)] ctx in
            choose (compare_ loc "=" (i ctx) (last ctx)) (rest ctx) further in
          choose (compare_ loc most (i ctx) (last ctx)) (round ~facts body follow) otherwise
      | Each {list;item;body} ->
          let list_type = Data.read ctx.types loc list.exp_type and item = Data.read ctx.types loc item in
          let shape name args = node loc list_type "construct" ["family",`String "list"; "name",`String name; "args",`List args] in
          let case pattern body = `Assoc ["pattern",pattern; "body",body] in
          let fresh () = reserve ctx in
          let more = Pure_expr.local ~ty:item fresh loc "item" (fun first x ->
            Pure_expr.local ~ty:list_type fresh loc "rest" (fun others rest ->
              case (shape "::" [first;others]) (round (body ctx x) (again [rest])))) in
          node loc !answer "match" ["subject",current ctx loc (remaining,list.exp_type); "cases",`List [case (shape "[]" []) otherwise; more]] in
    patterns,inputs,!answer,["body",body] in
  let arity = List.length leading + List.length cells in
  let enter ctx values =
    let v = Option.value ctx.rules ~default:{keeps=None; accepts=None; answers=None; givens=[]; used=None} in
    let start_of (id,_) = Option.bind (lookup_slot ctx id) (fun slot -> List.assoc_opt slot ctx.constants) in
    let answers = if List.memq e ctx.final then v.answers else None in
    let also = List.map (Option.fold ~none:"" ~some:string_of_int) (List.map start_of cells)
      @ List.map (Option.fold ~none:"" ~some:fst) [v.keeps;answers] in
    let i,answer = once ctx e ~also (fun () ->
      if v.keeps <> None then claim loc v;
      let givens = if v.keeps = None && answers = None then [] else v.givens in
      let named rule more = Option.fold ~none:[] ~some:(fun rule -> [named loc rule (givens @ more)]) rule in
      (* The author doesn't see the rest of a list. *)
      let index = match shape with Count {index;_} -> [index,integer] | _ -> [] in
      let index_facts,first = match shape with
        | Count {index;first;up;_} ->
            [Facts.compared loc index ((if up then ">=" else "<="),(beginning first,0))],
            (match beginning first with Variable id -> join givens [id,integer] | _ -> givens)
        | _ -> [],givens in
      (* A counter that starts at a constant and only goes one way never gets back past it. *)
      let counter (id,_ as cell) =
        match start_of cell,direction e id with
        | Some start,Some op -> [Facts.compared loc id (op,(Constant start,0))]
        | _ -> [] in
      let result = own ctx e "answer" in
      let given = {params=List.map fst (leading @ cells); before=index_facts @ List.concat_map counter cells @ named v.keeps (index @ cells);
                   answer=Some result; after=named answers [result,integer]} in
      let i = lift ~first ~kind:"loop" ~given ctx loc ~source:e ~label:"loop" ~id:(own ctx e "a loop") ~arity define in
      i,!answer) in
    call_inner ctx loc answer i (values @ List.map (current ctx loc) cells) in
  if Data.arity ctx.types > 0 then fail loc "write the types of the values around this loop";
  match shape with
  | While _ -> enter ctx []
  | Each {list;_} -> enter ctx [r.read ctx list]
  | Count {first;last;_} ->
      let define id bound next =
        let value = bound.value ctx in
        let pattern = renew ctx loc (id,integer) in
        Facts.add ctx (List.map (fun value -> Facts.compared loc id ("=",value)) (Option.to_list bound.simple));
        bind_in loc pattern value (next ()) in
      let enter () =
        if beginning first = Variable start then define start first (fun () -> enter ctx [current ctx loc (start,integer)])
        else enter ctx [first.value ctx] in
      if last.steady then enter () else define limit last enter
