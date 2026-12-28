(* [=] is true for the same value, and only for the same value.

   So a proof can put one of two lists in place of the other: after [insert x l = m], what is known
   about [sort m] holds for [sort (insert x l)]. This writes both theorems for the function that
   compares two values, such as [equal·list·int], with a case for each constructor. AnTT computes
   the function there, and only has to know the same about the parts. *)
open Program

(* [equal a b] is true, so [a] is [b]. *)
let only f = "exact₀" ^ f

(* [equal a a] is true. *)
let always f = "itself₀" ^ f

exception Other

let local slot = Model.local (Some slot)
let bounds = [ Target.low; Target.high ]

(* A test of two parts, or two such tests. *)
type test =
  | Numbers of int * int
  | Flags of int * int
  | Tags of Resolved.expr * int * int  (* Two values of an enumeration, with the whole test. *)
  | Values of string * int * int  (* With the function that compares them. *)
  | Both of (test * string) * (test * string)  (* With the programs. *)

(* [x = y] for two booleans, or for an enumeration with this name. *)
let compared (e : Resolved.expr) =
  match e.source.term with
  | Primitive { name = "="; family = Some family; args = [ { term = Var x; _ }; { term = Var y; _ } ]; _ } when family <> "int" -> Some (family, x, y)
  | _ -> None

let tags (e : Resolved.expr) = match compared e with Some (family, _, _) -> "tags" ^ Text.inner_dot ^ family | None -> raise Other

let rec test (d : Resolved.definition) (e : Resolved.expr) =
  let whole e = test d e, Model.expression ~again:Model.run ~checked:true e in
  match e.node with
  | _ when compared e <> None ->
    let family, x, y = Option.get (compared e) in
    if family = "bool" then Flags (x, y) else Tags (e, x, y)
  | Choose (a, b, { node = Boolean false; _ }) -> let a = whole a in Both (a, whole b)
  | Compare (Equal, { node = Var x; _ }, { node = Var y; _ }) -> Numbers (x, y)
  | Call { callee; args = [ { node = Var x; _ }; { node = Var y; _ } ]; types = []; library = None; guard = None }
    when Equality.own callee.func -> Values (callee.func.name, x, y)
  | Again { callee; args = [ { node = Var x; _ }; { node = Var y; _ } ]; guard = None } when callee = d.func.name -> Values (callee, x, y)
  | _ -> raise Other

(* Proofs that each two parts are the same, if [known] proves the test. *)
let rec apart test known =
  match test with
  | Numbers (x, y) -> [ (x, y), Text.app "Recursion.number" [ local x; local y; known ] ]
  | Flags (x, y) -> [ (x, y), Text.app "Recursion.flag" [ local x; local y; known ] ]
  | Tags (e, x, y) -> [ (x, y), Text.app (only (tags e)) [ local x; local y; known ] ]
  | Values (f, x, y) -> [ (x, y), Text.app (only f) (bounds @ [ local x; local y; known ]) ]
  | Both ((a, left), (b, right)) ->
    let both = Text.app "Recursion.conjunct" [ left; right; known ] in
    apart a (both ^ ".0") @ apart b (both ^ ".1")

(* A proof of a test that compares each part with itself. *)
let rec together test =
  match test with
  | Numbers (x, _) -> Text.app "Recursion.same_number_again" [ local x ]
  | Flags (x, _) -> Text.app "Recursion.flag_again" [ local x ]
  | Tags (e, x, _) -> Text.app (always (tags e)) [ local x ]
  | Values (f, x, _) -> Text.app (always f) (bounds @ [ local x ])
  | Both ((a, left), (b, right)) -> Text.app "Recursion.agreed" [ left; right; together a; together b ]

(* One constructor on the left, and what follows for each one on the right. *)
let clauses (d : Resolved.definition) ((shapes : Resolved.shape list), (body : Resolved.expr)) =
  let slot (s : Resolved.shape) = if s.made = None && s.slot <> None then Option.get s.slot else raise Other in
  let slots = List.map (function Some slot -> slot | None -> raise Other) in
  (* With several constructors, those that differ share one [false]. *)
  let body = match body.node with Share { default = { node = Boolean false; _ }; body; _ } -> body | _ -> body in
  let tag, parts, arms = match shapes, body.node with
    | [ { made = Some (tag, parts); _ } ], Switch { subject = { node = Var _; _ }; arms } when tag <> "" -> tag, parts, arms
    | _ -> raise Other in
  let value names = Eliminators.construct tag names in
  let head name args proof = String.concat " " ((name d.func.name :: bounds) @ args) ^ " = " ^ proof in
  let blank parts = List.map (fun _ -> "_") parts in
  let same = List.map (fun (other, right, body) ->
    if other <> tag then head only [ value (blank parts); Eliminators.construct other (blank right); "h₀" ] "Machine.conflict refl h₀"
    else if parts = [] then head only [ value []; value []; "h₀" ] "refl"
    else begin
      let left = List.map slot parts and right = slots right in
      let proofs = apart (test d body) "h₀" in
      if List.map fst proofs <> List.combine left right then raise Other;
      (* Change one part after another. *)
      let change i (_, proof) =
        let part j (x, y) = if j = i then "v₀" else local (if j < i then y else x) in
        Text.app "ap₀" [ Printf.sprintf "(λ v₀. %s)" (value (List.mapi part (List.combine left right))); proof ] in
      let rec chain = function [ last ] -> last | step :: rest -> Text.app "Recursion.chain" [ step; chain rest ] | [] -> raise Other in
      head only [ value (List.map local left); value (List.map local right); "h₀" ] (chain (List.mapi change proofs))
    end) arms in
  let again =
    let _, right, body = List.find (fun (other, _, _) -> other = tag) arms in
    if parts = [] then head always [ value [] ] "refl"
    else begin
      let left = List.map slot parts in
      let places = List.combine (slots right) left in
      let rec rename (e : Resolved.expr) = match e.node with
        | Var y when List.mem_assoc y places -> { e with node = Var (List.assoc y places) }
        | _ -> Resolved.map rename e in
      head always [ value (List.map local left) ] (together (test d (rename body)))
    end in
  same, again

let theorem name statement clauses = name, String.concat "\n" (Printf.sprintf "pub %s : %s" name statement :: clauses)
let succeeds program = program ^ ".0 (λ v₀. v₀ ≡ true)"

(* The same for an enumeration, where [=] isn't a function but a test of each constructor. *)
let enumeration layouts (e : Resolved.expr) =
  let _, x, y = Option.get (compared e) in
  let ty = match e.source.term with Primitive { args = a :: _; _ } -> a.ty | _ -> raise Other in
  let choices = List.map fst (Option.get (Layouts.choices layouts ty)) in
  let at a b =
    let rec put (e : Resolved.expr) = match e.node with
      | Var slot when slot = x -> { e with node = Resolved.Var a }
      | Var slot when slot = y -> { e with node = Resolved.Var b }
      | _ -> Resolved.map put e in
    succeeds (Model.expression ~checked:true (put e)) in
  let value tag = Eliminators.construct tag [] in
  let pair a b = Printf.sprintf "%s %s %s h₀ = %s" (only (tags e)) (value a) (value b) (if a = b then "refl" else "Machine.conflict refl h₀") in
  let given names = Printf.sprintf "(%s : %s)" (String.concat " " (List.map local names)) (Spelling.ty ty) in
  [ theorem (only (tags e)) (Printf.sprintf "%s → %s → %s ≡ %s" (given [ 0; 1 ]) (at 0 1) (local 0) (local 1))
      (List.concat_map (fun a -> List.map (pair a) choices) choices);
    theorem (always (tags e)) (Printf.sprintf "%s → %s" (given [ 0 ]) (at 0 0))
      (List.map (fun tag -> Printf.sprintf "%s %s = refl" (always (tags e)) (value tag)) choices) ]

let theorems layouts (d : Resolved.definition) =
  match d.structure, d.func.inputs with
  | Some { places = [ 0 ]; cases }, [ (Data (family, _) as ty); _ ]
    when family <> "option" && d.func.arity = 0 && d.given = [] && List.length d.group = 1 ->
    let rec enumerations (e : Resolved.expr) =
      match compared e with
      | Some ("bool", _, _) -> []
      | Some _ -> enumeration layouts e
      | None -> List.concat_map enumerations (Resolved.children e) in
    let ty = Spelling.ty ty in
    let holds a b = succeeds (Text.app (Model.run d.func.name) (bounds @ [ a; b ])) in
    let limits = Printf.sprintf "(%s : ℤ)" (String.concat " " bounds) in
    let same, again = List.split (List.map (clauses d) cases) in
    List.concat_map (fun (_, body) -> enumerations body) cases
    @ [ theorem (only d.func.name) (Printf.sprintf "%s → (a₀ b₀ : %s) → %s → a₀ ≡ b₀" limits ty (holds "a₀" "b₀")) (List.concat same);
        theorem (always d.func.name) (Printf.sprintf "%s → (a₀ : %s) → %s" limits ty (holds "a₀" "a₀")) again ]
  | _ -> raise Other

(* The functions for the types of the parts, and those that they need. *)
let rec below (d : Resolved.definition) =
  let rec calls (e : Resolved.expr) =
    (match e.node with Call { callee; _ } -> [ callee ] | _ -> []) @ List.concat_map calls (Resolved.children e) in
  List.concat_map (fun (c : Resolved.definition) -> below c @ [ c ]) (List.concat_map calls (Resolved.parts d.body))

let possible layouts (d : Resolved.definition) =
  Equality.own d.func && List.for_all (fun d -> match theorems layouts d with _ -> true | exception Other -> false) (below d @ [ d ])

(* The theorems for these functions, each after those that it uses. *)
let blocks layouts used =
  let add all (name, text) = if List.mem_assoc name all then all else all @ [ name, text ] in
  let all = List.concat_map (theorems layouts) (List.concat_map (fun d -> below d @ [ d ]) used) in
  List.map snd (List.fold_left add [] all)
