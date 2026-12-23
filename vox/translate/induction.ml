(* Proofs about functions on plain data. Every row of cases computes, and a row with smaller parts
   uses the claim about them.

   For [a = b] the claim says that the two sides are equal, and not only that the comparison is
   true, because then AnTT can put one for the other:

     equation₀same : (p₀ : tree) → left₀same p₀ ≡ right₀same p₀
     check_same : (p₀ : tree) → same p₀ ≡ true *)
open Program

(* {1 What AnTT has to know about Booleans and integers} *)

let laws = "bool₀laws"

(* The order of arguments doesn't matter, [cond] is another way to write both operators, and [not]
   goes to the parts. *)
let laws_code =
  let binary op short =
    let row law x y = Printf.sprintf "%s₀%s %s %s" op law x y in
    let all law type_ rows = String.concat "\n" (Printf.sprintf "%s₀%s : %s" op law type_ :: List.map (fun row -> row ^ " = refl") rows) in
    [ all "cond" (if short = "&&" then "(a b : Bool) → cond a b false ≡ (a && b)" else "(a b : Bool) → cond a true b ≡ (a || b)")
        [ row "cond" "false" "b"; row "cond" "true" "b" ];
      all "assoc" (Printf.sprintf "(a b c : Bool) → ((a %s b) %s c) ≡ (a %s (b %s c))" short short short short)
        [ row "assoc" "false" "b c"; row "assoc" "true" "b c" ];
      all "first" (Printf.sprintf "(a b c : Bool) → (a %s (b %s c)) ≡ (b %s (a %s c))" short short short short)
        (List.concat_map (fun a -> List.map (fun b -> row "first" a (b ^ " c")) [ "false"; "true" ]) [ "false"; "true" ]);
      all "swap" (Printf.sprintf "(a b : Bool) → (a %s b) ≡ (b %s a)" short short)
        (List.concat_map (fun a -> List.map (row "swap" a) [ "false"; "true" ]) [ "false"; "true" ]) ] in
  let names = List.concat_map (fun op -> List.map (( ^ ) (op ^ "₀")) [ "cond"; "assoc"; "first"; "swap" ]) [ "and"; "or" ] in
  let not_ = {|not₀twice : (a : Bool) → not (not a) ≡ a
not₀twice false = refl
not₀twice true = refl

not₀and : (a b : Bool) → not (a && b) ≡ (not a || not b)
not₀and false b = refl
not₀and true b = refl

not₀or : (a b : Bool) → not (a || b) ≡ (not a && not b)
not₀or false b = refl
not₀or true b = refl|} in
  let names = names @ [ "not₀twice"; "not₀and"; "not₀or" ] in
  String.concat "\n\n" (binary "and" "&&" @ binary "or" "||" @ [ not_; Printf.sprintf "ruleset %s = %s" laws (Text.product names) ])

(* A comparison is a type's own test, or a function of [Equality]. It is true of a value and itself. *)
let same family = "same₀" ^ family
let agrees family = "agrees₀" ^ family

let comparison family =
  if family = "int" then "orderInt₀ false true false" else if String.starts_with ~prefix:Equality.prefix family then family else Splits.equality family

let simple_same (family, tags) =
  if family = "int" then
    {|same₀nat : (n₀ : ℕ) → orderNat₀ false true false n₀ n₀ ≡ true
same₀nat zero₀ = refl
same₀nat (suc₀ n₀) = same₀nat n₀

same₀int : (x₀ : ℤ) → orderInt₀ false true false x₀ x₀ ≡ true
same₀int (pos₀ n₀) = same₀nat n₀
same₀int (negsuc₀ n₀) = same₀nat n₀|}
  else
    String.concat "\n"
      (Printf.sprintf "%s : (x₀ : %s) → %s x₀ x₀ ≡ true" (same family) (Spelling.family family) (comparison family)
       :: List.map (fun tag -> Printf.sprintf "%s %s = refl" (same family) (Spelling.make tag [])) tags)

(* A comparison of a type with parts compares those, and calls itself for the smaller ones. *)
let compared (f : func) =
  let rec tests (e : expr) =
    match e.term with
    | Primitive { name = "&&"; args; _ } -> List.concat_map tests args
    | Primitive { name = "="; family = Some family; args = { term = Var slot; _ } :: _; _ } | Call (family, { term = Var slot; _ } :: _) -> [ family, slot ]
    | _ -> [] in
  let arm (case : case) =
    let answer = match case.body.term with Match (_, first :: _) -> first.body | _ -> case.body in
    case.pattern, tests answer in
  match f.body with Expression { term = Match (_, cases); _ } -> List.map arm cases | _ -> []

let same_block (fs : func list) =
  let theorem (f : func) =
    let line (pattern, tests) =
      let name p = match p.shape with Bind { slot; _ } -> Text.indexed "x" slot | _ -> "_" in
      let whole = match pattern.shape with
        | Case { constructor; parts; _ } -> Spelling.make constructor.tag (List.map name parts)
        | Product parts -> Text.product (List.map name parts)
        | _ -> name pattern in
      let known = List.map (fun (family, slot) -> Text.app (same family) [ Text.indexed "x" slot ]) tests in
      Printf.sprintf "%s %s = %s" (same f.name) whole
        (match known with [] -> "refl" | [ one ] -> "Prim.simp " ^ one | several -> "Prim.simp " ^ Text.product several) in
    let head = Printf.sprintf "%s : (x₀ : %s) → %s x₀ x₀ ≡ true" (same f.name) (Spelling.ty (List.hd f.inputs)) f.name in
    String.concat "\n" (head :: List.map line (compared f)) in
  Blocks.write (List.map theorem fs)

let agrees_code ty family =
  Printf.sprintf "%s : (x₀ y₀ : %s) → x₀ ≡ y₀ → %s x₀ y₀ ≡ true\n%s x₀ y₀ e₀ = Prim.simp (e₀, %s y₀)"
    (agrees family) ty (comparison family) (agrees family) (same family)

(* What proofs with these [families] rely on. *)
let support ~functions ~domains families =
  let blocks = Splits.blocks (List.filter Equality.own functions) in
  let needs (f : func) = List.concat_map (fun (_, tests) -> List.map fst tests) (compared f) in
  let rec reach found = function
    | [] -> found
    | name :: rest when List.mem name found -> reach found rest
    | name :: rest ->
      let more = match List.find_opt (fun (f : func) -> f.name = name) functions with Some f when Equality.own f -> needs f | _ -> [] in
      reach (name :: found) (more @ rest) in
  let used = reach [] families in
  let simple = List.filter (fun (family, _) -> List.mem family used) (("int", []) :: domains) in
  let own = List.filter (List.exists (fun (f : func) -> List.mem f.name used)) blocks in
  let ty family = match List.find_opt (fun (f : func) -> f.name = family) functions with
    | Some f when Equality.own f -> Spelling.ty (List.hd f.inputs)
    | _ -> Spelling.family family in
  List.map simple_same simple @ List.map same_block own @ List.map (fun family -> agrees_code (ty family) family) families

(* {1 The claim} *)

type sides = { left : func; right : func; family : string }

(* The two sides of a function that only compares them. *)
let sides f =
  let rec find (e : expr) =
    match e.term with
    | Let (p, value, body) ->
      let around (inner : expr) = { inner with term = Let (p, value, inner) } in
      Option.map (fun (a, b, family) -> around a, around b, family) (find body)
    | Primitive { name = "="; family = Some family; args = [ a; b ]; _ } -> Some (a, b, family)
    | Call (name, [ a; b ]) when String.starts_with ~prefix:Equality.prefix name -> Some (a, b, name)
    | _ -> None in
  let side prefix (e : expr) = { f with name = prefix ^ f.name; body = Expression e; output = e.ty; public = false; check = None } in
  match f.body with
  | Expression e when f.rules = [] && f.gate = None ->
    Option.map (fun (a, b, family) -> { left = side "left₀" a; right = side "right₀" b; family }) (find e)
  | _ -> None

(* A function that the proof is about, with its cases. The first one is the author's. *)
type member = { func : func; whole : ty option; rows : Splits.choice list list }

let variables (f : func) = List.mapi (fun i _ -> Text.indexed "p" i) f.inputs

let binders (f : func) =
  List.map (Printf.sprintf "{%s : Type 0}") (Spelling.parameters f.arity)
  @ List.map2 (fun x ty -> Printf.sprintf "(%s : %s)" x (Spelling.ty ty)) (variables f) f.inputs

(* The argument with smaller parts in a row, and those parts. *)
let smaller row =
  match List.find_index (fun (c : Splits.choice) -> c.children <> []) row with
  | Some at -> at, (List.nth row at).Splits.children
  | None -> -1, []

let put at child = List.mapi (fun i text -> if i = at then child else text)
let texts = List.map (fun (c : Splits.choice) -> c.text)

(* What a row can use: the claim [head] about each smaller part, and the same other arguments. *)
let direct ~head row =
  let at, children = smaller row in
  List.map (fun (ty, child) -> Text.app (head ty) (put at child (texts row))) children

let list = function [ one ] -> one | several -> Text.product several

(* One line for each row. [claim] names what is proved about a function. *)
let lines members ~claim { func; rows; _ } =
  let types = Spelling.parameters func.arity in
  let head ty = Spelling.instance (claim (List.find (fun m -> m.whole = Some ty) members).func) types in
  let line row =
    let at, children = smaller row in
    (* The other arguments of a recursive call can be different ones. *)
    let any (ty, child) =
      let names = List.mapi (fun i _ -> Text.indexed "y" i) func.inputs in
      let others = List.filteri (fun i _ -> i <> at) (List.map2 (fun y ty -> Printf.sprintf "(%s : %s)" y (Spelling.ty ty)) names func.inputs) in
      let call = Text.app (head ty) (put at child names) in
      if others = [] then call else Printf.sprintf "(λ %s. %s)" (String.concat " " others) call in
    let left name = String.concat " " (name :: texts row) in
    if children = [] then left (claim func) ^ " = refl"
    else
      Printf.sprintf "%s = Prim.first_of (Prim.simp %s, Prim.simp %s)" (left (Spelling.instance (claim func) types))
        (list (direct ~head row)) (Text.product (List.map any children @ [ laws ])) in
  List.map line rows

let inductive members = List.exists (fun m -> List.exists (List.exists (fun (c : Splits.choice) -> c.children <> [])) m.rows) members

let equation name = "equation₀" ^ name
let part name = "check₀" ^ name

(* The name of the property for a type inside, if this theorem is about one, such as [same·tree·list]. *)
let inner (f : func) theorem =
  let own name = if String.starts_with ~prefix:(f.name ^ Text.inner_dot) name then Some name else None in
  List.find_map (fun prefix -> Option.bind (Text.inside prefix "" theorem) own) [ equation ""; part "" ]

(* Does a generated theorem belong to the proof about [f]? *)
let belongs f theorem = theorem = Splits.claim f || theorem = equation f.name || inner f theorem <> None

type proof = { text : string list; compares : string option }  (* The comparison that it needs [support] for. *)

(* The theorem [name] about the first member, with what comes before it. [statement] says what the
   author claims, and [declare] writes functions that only the proof needs. *)
let prove ~name ~statement ~declare members =
  let f = (List.hd members).func in
  let block ~claim ~public conclusion =
    let theorem m =
      let head = if public && m.func == f then "pub " else "" in
      let type_ = if m.func == f && public then statement else String.concat " → " (binders m.func @ [ conclusion m.func ]) in
      String.concat "\n" (Printf.sprintf "%s%s : %s" head (claim m.func) type_ :: lines members ~claim m) in
    Blocks.write (List.map theorem members) in
  let applied (g : func) = String.concat " " (Spelling.generic g :: variables g) in
  let all = List.map (fun m -> sides m.func) members in
  match all with
  | Some { family; _ } :: _ when inductive members && List.for_all Option.is_some all ->
    let claim (g : func) = equation g.name in
    let conclusion g = let s = Option.get (sides g) in Printf.sprintf "%s ≡ %s" (applied s.left) (applied s.right) in
    let definitions = List.concat_map (fun s -> let s = Option.get s in [ declare s.left; declare s.right ]) all in
    let equation = Text.app (Spelling.instance (claim f) (Spelling.parameters f.arity)) (variables f) in
    let last =
      Printf.sprintf "pub %s : %s\n%s = %s _ _ %s" name statement
        (String.concat " " (Spelling.instance name (Spelling.parameters f.arity) :: variables f)) (agrees family) equation in
    { text = definitions @ [ block ~claim ~public:false conclusion; last ]; compares = Some family }
  | _ ->
    let claim (g : func) = if g == f then name else part g.name in
    let definitions = List.map (fun m -> declare { m.func with public = false }) (List.tl members) in
    { text = definitions @ [ block ~claim ~public:true (fun g -> applied g ^ " ≡ true") ]; compares = None }
