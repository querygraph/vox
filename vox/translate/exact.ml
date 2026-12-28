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
let clauses ~converse (d : Resolved.definition) ((shapes : Resolved.shape list), (body : Resolved.expr)) =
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
    if not converse then ""
    else if parts = [] then head always [ value [] ] "refl"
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

let calls (d : Resolved.definition) =
  let rec within (e : Resolved.expr) =
    (match e.node with Call { callee; _ } -> [ callee ] | _ -> []) @ List.concat_map within (Resolved.children e) in
  List.concat_map within (Resolved.parts d.body)

(* Two strings. The function that compares their bytes goes on only after two equal ones, so its
   steps tell that all are equal. There is no converse here: [a = a] needs to know that the length
   of the string is an integer, and nothing in these statements says so. *)
let is_text (d : Resolved.definition) = d.func.name = Equality.strings_name

let texts (d : Resolved.definition) =
  let rule = rule Requires (List.find (fun (c : Resolved.definition) -> c.func.name = Equality.bytes) (calls d)).func in
  (* What the call from this position returned *)
  let called start proof = match rule with
    | None -> proof
    | Some rule -> Printf.sprintf "(Texts.checked %s %s)" (Text.app (Model.run rule.predicate) (bounds @ [ "a₀"; "b₀"; start ])) proof in
  let steps = Model.steps Equality.bytes and scan = "alike₀" ^ Equality.bytes in
  let strings = "(a₀ b₀ : Machine.Buffer ℤ)" and all = "lo₀ hi₀ a₀ b₀" in
  let last = Text.app "Recursion.plenty" bounds in
  [ theorem scan
      (Printf.sprintf "(n₀ : ℕ) (lo₀ hi₀ : ℤ) %s (x₀ : ℤ) → %s → Machine.Le (pos₀ zero₀) x₀ → Texts.Alike a₀ b₀ x₀\nunfolding %s"
        strings (succeeds (Printf.sprintf "(%s n₀ %s x₀)" steps all)) steps)
      [ scan ^ " zero₀ _ _ _ _ _ h₀ _ = absurd h₀";
        Printf.sprintf "%s (suc₀ n₀) %s x₀ h₀ above₀ = Texts.onward a₀ b₀ x₀ above₀ (λ i₀ j₀." scan all;
        "  let known₀ = ((((h₀.0 above₀).0 i₀).0 j₀).1 (above₀, i₀)).1 (above₀, j₀) in";
        "  (Texts.number _ _ known₀,";
        Printf.sprintf "    %s n₀ %s (suc_ℤ x₀) %s (Machine.before above₀ (Machine.step x₀))))" scan all
          (called "(suc_ℤ x₀)" "(Texts.further _ _ known₀).1") ];
    theorem (only Equality.bytes)
      (Printf.sprintf "(lo₀ hi₀ : ℤ) %s → a₀.0 ≡ b₀.0 → %s → a₀ ≡ b₀" strings (succeeds (Text.app (Model.run Equality.bytes) [ all; "(pos₀ zero₀)" ])))
      [ Printf.sprintf "%s %s size₀ h₀ = Texts.same a₀ b₀ size₀ (λ j₀ p₀ q₀." (only Equality.bytes) all;
        Printf.sprintf "  %s %s %s (pos₀ zero₀) h₀ (Machine.same (pos₀ zero₀)) j₀ p₀.0 p₀ q₀)" scan last all ];
    theorem (only d.func.name)
      (Printf.sprintf "(lo₀ hi₀ : ℤ) %s → %s → a₀ ≡ b₀" strings (succeeds (Text.app (Model.run d.func.name) [ all ])))
      [ Printf.sprintf "%s %s h₀ = %s %s (Texts.number _ _ h₀) %s" (only d.func.name) all (only Equality.bytes) all
          (called "(pos₀ zero₀)" "(Texts.further _ _ h₀)") ] ]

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

let theorems ~converse layouts (d : Resolved.definition) =
  match d.structure, d.func.inputs with
  | _ when is_text d -> texts d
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
    let same, again = List.split (List.map (clauses ~converse d) cases) in
    List.concat_map (fun (_, body) -> enumerations body) cases
    @ theorem (only d.func.name) (Printf.sprintf "%s → (a₀ b₀ : %s) → %s → a₀ ≡ b₀" limits ty (holds "a₀" "b₀")) (List.concat same)
      :: (if converse then [ theorem (always d.func.name) (Printf.sprintf "%s → (a₀ : %s) → %s" limits ty (holds "a₀" "a₀")) again ] else [])
  | _ -> raise Other

(* The functions for the types of the parts, and those that they need. *)
let rec below (d : Resolved.definition) =
  if is_text d then [] else
  List.concat_map (fun (c : Resolved.definition) -> below c @ [ c ]) (calls d)

let possible layouts (d : Resolved.definition) =
  Equality.own d.func && List.for_all (fun d -> match theorems ~converse:true layouts d with _ -> true | exception Other -> false) (below d @ [ d ])

(* Does [d] compare a string somewhere? Then there is only the first theorem. *)
let has_text d = List.exists is_text (below d @ [ d ])

(* The theorems for these functions, each after those that it uses. *)
let blocks layouts used =
  let add all (name, text) = if List.mem_assoc name all then all else all @ [ name, text ] in
  let all = List.concat_map (fun d -> theorems ~converse:(not (has_text d)) layouts d) (List.concat_map (fun d -> below d @ [ d ]) used) in
  List.map snd (List.fold_left add [] all)

(* One part of a value with this constructor. If [S a] is [S b], taking the part of both says that [a]
   is [b]. A value with another constructor has no such part, so the function takes one to return then. *)
type taken = { ty : ty; tag : string; index : int }

let rec closed = function Param _ | Arrow _ | Capability _ -> false | Data (_, types) | Tuple types -> List.for_all closed types

let take { ty; tag; index } = Text.indexed ("take₀" ^ Eliminators.word tag ^ Text.inner_dot ^ Equality.spelled ty ^ Text.inner_dot) index

let pattern ty tag parts = match ty, tag with
  | Data ("option", _), "None" -> "none₀"
  | Data ("option", _), "Some" -> Text.app "some₀" parts
  | _ -> Eliminators.construct tag parts

let taking layouts ({ ty; tag; index } as taken) =
  let constructors = Option.get (Layouts.constructors layouts ty) in
  let part = Spelling.ty (List.nth (List.assoc tag constructors) index) in
  let row (other, types) =
    let value = pattern ty other (List.mapi (fun i _ -> if other = tag && i = index then "x₀" else "_") types) in
    Printf.sprintf "%s %s %s = %s" (take taken) (if other = tag then "_" else "d₀") value (if other = tag then "x₀" else "d₀") in
  String.concat "\n" (Printf.sprintf "abbrev pub %s : %s → %s → %s" (take taken) part (Spelling.ty ty) part :: List.map row constructors)
