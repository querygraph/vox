(* Functions that need each other, as in [let rec even n = ... and odd n = ...].

   If [odd] never calls itself, then [even] can have it as an inner function. After that [even]
   only calls itself, and [odd] is an ordinary function that comes next. The rest of the reader
   sees the two like this:

     let rec even n = let odd n = ... even ... in ...
     let odd n = ... even ...

   With more functions, the same step takes away one after another. If all that are left call
   themselves, they become one loop.

   Functions on types that need each other, or on a tree and its list of trees, stay as they are.
   Then the proof can follow the types. *)
open Typedtree
open Frontend
open Copies

(* The function [b] with [inner] defined inside, where its parameters are known. *)
let put interface inner b =
  let id = name inner in
  if not (mentions id b.vb_expr) then b
  else begin
    let fresh = Frontend.variable (Ident.name id) in
    let vb_pat = match inner.vb_pat.pat_desc with
      | Tpat_var v -> {inner.vb_pat with pat_desc=Tpat_var {v with id=fresh}}
      | _ -> inner.vb_pat in
    let own = {inner with vb_pat; vb_expr=copy [] inner.vb_expr; vb_attributes=rules interface inner} in
    let define e = if mentions fresh e then {e with exp_desc=Texp_let (Nonrecursive,[own],e)} else e in
    let e = copy [id,fresh] b.vb_expr in
    let body = match e.exp_desc with
      | Texp_function ({body=Tfunction_body e;_} as f) -> Texp_function {f with body=Tfunction_body (define e)}
      | Texp_function ({body=Tfunction_cases c;_} as f) ->
          let case c = {c with c_rhs=define c.c_rhs; c_guard=Option.map define c.c_guard} in
          Texp_function {f with body=Tfunction_cases {c with fc_cases=List.map case c.fc_cases}}
      | _ -> fail b.vb_loc "expected a function" in
    {b with vb_expr={e with exp_desc=body}}
  end

(* One definition after another. *)
let rec separate interface bindings =
  match bindings with
  | [] -> []
  | [b] -> [(if mentions (name b) b.vb_expr then Asttypes.Recursive else Nonrecursive),b]
  | _ ->
      (* The last one goes first, because a reader expects the first to be the main one. *)
      match List.find_opt (fun b -> not (mentions (name b) b.vb_expr)) (List.rev bindings) with
      | Some b -> separate interface (List.map (put interface b) (List.filter (fun o -> o != b) bindings)) @ [Asttypes.Nonrecursive,b]
      | None -> List.map (fun b -> Asttypes.Nonrecursive,b) (Merged.separate interface bindings)

(* Does each of these take a value of a [linked] type? A rule about the arguments needs the calls
   in one place, so such functions don't stay. *)
let stay linked interface bindings =
  let mentions (p : pattern) =
    let found = ref false in
    let rec visit ty =
      (match Types.get_desc ty with
      | Tconstr (Pident id,_,_) when List.exists (Ident.same id) linked -> found := true
      | _ -> ());
      Btype.iter_type_expr visit ignore ty in
    visit p.pat_type;
    !found in
  let takes b = match b.vb_expr.exp_desc with
    | Texp_function {params;body;_} ->
        List.exists (fun p -> match p.fp_kind with Tparam_pat p | Tparam_optional_default (p,_,_) -> mentions p) params
        || (match body with Tfunction_cases {fc_cases=c :: _;_} -> mentions c.c_lhs | _ -> false)
    | _ -> false in
  List.for_all (fun b -> takes b && rules interface b = []) bindings

let several = function Asttypes.Recursive,_ :: _ :: _ -> true | _ -> false

let rewrite interface items =
  let linked = Type_groups.linked items in
  let base = Tast_mapper.default in
  let expr self e =
    let e = base.expr self e in
    match e.exp_desc with
    | Texp_let (flag,bindings,body) when several (flag,bindings) ->
        List.fold_right (fun (flag,b) body -> {e with exp_desc=Texp_let (flag,[b],body)}) (separate [] bindings) body
    | _ -> e in
  let mapper = {base with expr} in
  let item i = match (mapper.structure_item mapper i).str_desc with
    | Tstr_value (Recursive,(_ :: _ :: _ as bindings)) when not (stay linked interface bindings) ->
        List.map (fun (flag,b) -> {i with str_desc=Tstr_value (flag,[b]); str_loc=b.vb_loc}) (separate interface bindings)
    (* Without [rec] none of them can see another one. *)
    | Tstr_value (Nonrecursive,(_ :: _ :: _ as bindings)) ->
        List.map (fun b -> {i with str_desc=Tstr_value (Nonrecursive,[b]); str_loc=b.vb_loc}) bindings
    | str_desc -> [{i with str_desc}] in
  List.concat_map item items
