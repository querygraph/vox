(* Proofs about functions on plain data. Every row of cases computes, and a row with smaller parts
   uses the claim about them.

   For [a = b] the claim says that the two sides are equal, and not only that the comparison is
   true, because then AnTT can put one for the other:

     equation₀same : (p₀ : tree) → left₀same p₀ ≡ right₀same p₀
     check_same : (p₀ : tree) → same p₀ ≡ true *)
open Program

(* {1 What AnTT has to know about Booleans and integers} *)

let laws = "bool₀laws"
let swap operator = if operator = "&&" then "and₀swap" else "or₀swap"

(* The ones that never change an order. AnTT can sort the two sides of an equation differently, if it
   shows a function on one side and its cases on the other. *)
let short_laws = "bool₀short"

(* The order of arguments doesn't matter, [cond] is another way to write both operators, and [not]
   goes to the parts. *)
let laws_code ~compared =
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
  let names = List.concat_map (fun op -> List.map (( ^ ) (op ^ "₀")) [ "assoc"; "first"; "swap" ]) [ "and"; "or" ] in
  let not_ = {|not₀twice : (a : Bool) → not (not a) ≡ a
not₀twice false = refl
not₀twice true = refl

not₀and : (a b : Bool) → not (a && b) ≡ (not a || not b)
not₀and false b = refl
not₀and true b = refl

not₀or : (a b : Bool) → not (a || b) ≡ (not a && not b)
not₀or false b = refl
not₀or true b = refl|} in
  (* What a side does that is known, or the same as the other one. *)
  let simple name left right =
    let name = name ^ "₀" in
    Printf.sprintf "%s : (a : Bool) → (%s) ≡ %s\n%s false = refl\n%s true = refl" name left right name name in
  let short =
    [ simple "and₀false" "a && false" "false"; simple "and₀true" "a && true" "a"; simple "and₀same" "a && a" "a";
      simple "or₀false" "a || false" "a"; simple "or₀true" "a || true" "true"; simple "or₀same" "a || a" "a";
      "cond₀same₀ : (a b : Bool) → cond a b b ≡ b\ncond₀same₀ false b = refl\ncond₀same₀ true b = refl" ] in
  let short_names = [ "and₀cond"; "or₀cond"; "not₀twice"; "and₀false₀"; "and₀true₀"; "and₀same₀"; "or₀false₀"; "or₀true₀"; "or₀same₀"; "cond₀same₀" ] in
  let names = names @ [ "not₀and"; "not₀or"; short_laws ] in
  (* [equal₀bool] is only there if the module compares Booleans. *)
  let rows = [ "true b", "b"; "false b", "not b"; "b true", "b"; "b false", "not b" ] in
  let name args = "same₀" ^ String.concat "₀" (String.split_on_char ' ' args) in
  let row (args, answer) =
    Printf.sprintf "%s : (b : Bool) → equal₀bool %s ≡ %s\n%s false = refl\n%s true = refl" (name args) args answer (name args) (name args) in
  let nots =
    {|same₀not₀left : (a b : Bool) → equal₀bool (not a) b ≡ not (equal₀bool a b)
same₀not₀left false false = refl
same₀not₀left false true = refl
same₀not₀left true false = refl
same₀not₀left true true = refl

same₀not₀right : (a b : Bool) → equal₀bool a (not b) ≡ not (equal₀bool a b)
same₀not₀right false false = refl
same₀not₀right false true = refl
same₀not₀right true false = refl
same₀not₀right true true = refl|} in
  let comparisons = if compared then List.map row rows @ [ nots ] else [] in
  let names = names @ if compared then List.map (fun (args, _) -> name args) rows @ [ "same₀not₀left"; "same₀not₀right" ] else [] in
  String.concat "\n\n" (binary "and" "&&" @ binary "or" "||" @ not_ :: short @ comparisons @ List.map (fun (set, names) -> Printf.sprintf "ruleset %s = %s" set (Text.product names)) [ short_laws, short_names; laws, names ])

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

(* A function that the proof is about, with its cases. The first one is the author's. *)
type member = {
  func : func;
  whole : ty option;
  rows : Splits.choice list list;
  order : int list;  (* The arguments, best one for an induction first. *)
}

let variables (f : func) = List.mapi (fun i _ -> Text.indexed "p" i) f.inputs

let binders (f : func) =
  List.map (Printf.sprintf "{%s : Type 0}") (Spelling.parameters f.arity)
  @ List.map2 (fun x ty -> Printf.sprintf "(%s : %s)" x (Spelling.ty ty)) (variables f) f.inputs

(* The first argument with smaller parts in a row, and those parts. *)
let smaller order row =
  match List.find_opt (fun i -> (List.nth row i).Splits.children <> []) order with
  | Some at -> at, (List.nth row at).Splits.children
  | None -> -1, []

let put at child = List.mapi (fun i text -> if i = at then child else text)
let texts = List.map (fun (c : Splits.choice) -> c.text)

(* What a row can use: the claim [head] about each smaller part, and the same other arguments. *)
let direct ~head order row =
  let at, children = smaller order row in
  List.map (fun (ty, child) -> Text.app (head ty) (put at child (texts row))) children

let list = function [ one ] when not (String.starts_with ~prefix:Rewriting.reversed one) -> one | several -> Text.product several

(* [search] applies lemmas backward from the goal, also those with conditions. *)
let search known rules = "Prim.search " ^ Text.product (Premises.logic :: known @ List.map (fun (r : Rewriting.t) -> r.entry) rules)

(* The ways to finish a row with what is [known] about its parts, and with [rules] from earlier
   properties. Those that swap things come last, because AnTT can go round in a circle with them. *)
let tactics rules known =
  let conditional = Rewriting.of_role Conditional rules and swaps = Rewriting.of_role Swaps rules and plain = Rewriting.of_role Plain rules in
  let simp when_ rules =
    if when_ = [] then [] else [ "Prim.simp " ^ Text.product (known @ List.map (fun (r : Rewriting.t) -> r.entry) rules @ [ laws ]) ] in
  simp known [] @ simp plain plain @ simp swaps (plain @ swaps) @ if conditional = [] then [] else [ search known (conditional @ plain) ]

let first = function [ one ] -> one | several -> Printf.sprintf "Prim.first_of (%s)" (String.concat ", " several)

(* Does the claim combine truth values, as in [even (append a b) = (even a = even b)]? Then a case can
   need more than computing. A comparison that is the whole claim doesn't count. *)
let combines_truth f =
  let combines e = match e.term with
    | Primitive { name = "&&" | "||" | "not"; _ } | Primitive { name = "="; family = Some "bool"; _ } -> true
    | _ -> false in
  let claim = match Rewriting.sides f with Some { family = "bool"; _ } -> 1 | _ -> 0 in
  List.length (List.filter combines (expressions f)) > claim

(* What a rule about any arguments can be used with: those of this row, and constants that the property
   calls a function with. *)
let values func row =
  let constant (e : expr) = match e.term with
    | Integer n when e.ty = int -> Some (e.ty, Spelling.integer n)
    | Make ({ tag; _ }, []) when e.ty <> bool -> Some (e.ty, Spelling.make tag [])
    | _ -> None in
  let constants (e : expr) = match e.term with Call (_, args) -> List.filter_map constant args | _ -> [] in
  List.combine func.inputs (texts row) @ List.concat_map constants (expressions func)

(* One line for each row. [claim] names what is proved about a function, and [entry] makes a rule
   of a proof of it. With [conditions], the line gets a proof of each. *)
let lines ?(conditions = 0) members ~claim ~entry ~rules { func; rows; order; _ } =
  let types = Spelling.parameters func.arity in
  let head ty = Spelling.instance (claim (List.find (fun m -> m.whole = Some ty) members).func) types in
  let line row =
    let rules = List.concat_map (Rewriting.filled (values func row)) rules in
    let at, children = smaller order row in
    (* The other arguments of a recursive call can be different ones. *)
    let any (ty, child) =
      let names = List.mapi (fun i _ -> Text.indexed "y" i) func.inputs in
      let others = List.filteri (fun i _ -> i <> at) (List.map2 (fun y ty -> Printf.sprintf "(%s : %s)" y (Spelling.ty ty)) names func.inputs) in
      let call = Text.app (head ty) (put at child names) in
      entry (if others = [] then call else Printf.sprintf "(λ %s. %s)" (String.concat " " others) call) in
    let left name = String.concat " " (name :: texts row) in
    if conditions > 0 then
      let given = List.init conditions (Text.indexed "h") in
      let known = List.map any children in
      let known = List.filter (fun call -> not (List.mem call known)) (direct ~head order row) @ known in
      let plain = Rewriting.of_role Conditional rules @ Rewriting.of_role Plain rules in
      String.concat " " (left (if children = [] then claim func else Spelling.instance (claim func) types) :: given) ^ " = " ^ search (known @ given) plain
    else if children = [] then
      let logic = if combines_truth func then [ "Prim.simp " ^ laws ] else [] in
      left (claim func) ^ " = " ^ (match logic @ tactics rules [] with [] -> "refl" | ways -> first ("Prim.search refl" :: ways))
    else
      let same = List.map entry (direct ~head order row) and known = List.map any children in
      let entries role = List.map (fun (r : Rewriting.t) -> r.entry) (Rewriting.of_role role rules) in
      let careful more = "Prim.simp " ^ Text.product (same @ entries Plain @ more @ [ short_laws ]) in
      (* AnTT takes the first law that fits. *)
      let turned = "Prim.simp " ^ Text.product (entries Turned @ same @ entries Plain @ entries Lifts @ [ short_laws ]) in
      left (Spelling.instance (claim func) types) ^ " = "
      ^ first ((("Prim.simp " ^ list same) :: tactics rules known) @ [ careful [] ]
                  @ (if entries Lifts = [] then [] else [ careful (entries Lifts) ])
                  (* An earlier property can change a call, so that the claim about the rest no longer fits. *)
                  @ (match List.partition (fun (r : Rewriting.t) -> r.stated) (Rewriting.of_role Plain rules) with
                     | _ :: _, (_ :: _ as free) -> [ "Prim.simp " ^ Text.product (same @ List.map (fun (r : Rewriting.t) -> r.entry) free @ entries Lifts @ [ short_laws ]) ]
                     | _ -> [])
                  @ (if entries Turned = [] then [] else [ turned ])
                  (* The claim about the rest can send AnTT round in a circle, and the other laws may be enough. *)
                  @ if entries Plain = [] then [] else [ "Prim.simp " ^ Text.product (entries Plain @ entries Lifts @ [ laws ]) ]) in
  List.map line rows

let inductive members = List.exists (fun m -> List.exists (List.exists (fun (c : Splits.choice) -> c.children <> [])) m.rows) members

let equation name = "equation₀" ^ name
let part name = "check₀" ^ name

(* The name of the property for a type inside, if this theorem is about one, such as [same·tree·list]. *)
let inner (f : func) theorem =
  let own name = if String.starts_with ~prefix:(f.name ^ Text.inner_dot) name then Some name else None in
  List.find_map (fun prefix -> Option.bind (Text.inside prefix "" theorem) own) [ equation ""; part ""; Premises.given "" ]

(* Does a generated theorem belong to the proof about [f]? *)
let belongs f theorem = List.mem theorem [ Splits.claim f; equation f.name; Premises.given f.name ] || inner f theorem <> None

type proof = { text : string list; compares : string option }  (* The comparison that it needs [support] for. *)

(* The theorem [name] about the first member, with what comes before it. [statement] says what the
   author claims, and [declare] writes functions that only the proof needs. The proof can use the
   [rules], and it says what it proves as an equation if that is [used] later. *)
let prove ~name ~statement ~declare ~rules ~used members =
  let f = (List.hd members).func in
  let block ?conditions ~claim ~entry ~public conclusion =
    let theorem m =
      let head = if public && m.func == f then "pub " else "" in
      let type_ = if m.func == f && public then statement else String.concat " → " (binders m.func @ [ conclusion m.func ]) in
      String.concat "\n" (Printf.sprintf "%s%s : %s" head (claim m.func) type_ :: lines ?conditions members ~claim ~entry:(entry m.func) ~rules m) in
    Blocks.write (List.map theorem members) in
  let applied (g : func) = String.concat " " (Spelling.generic g :: variables g) in
  let apply name = String.concat " " (Spelling.instance name (Spelling.parameters f.arity) :: variables f) in
  let all = List.map (fun m -> Rewriting.sides m.func) members in
  let split = List.map (fun m -> m.func, Premises.read m.func) members in
  let count = function _, Some (p : Premises.t) -> List.length p.conditions | _, None -> 0 in
  let conditions = count (List.hd split) in
  let premises (g : func) = Option.get (List.assq g split) in
  (* From proofs of the conditions to one of the conclusion. *)
  let given (g : func) =
    let p = premises g in
    String.concat " → " (List.map (fun c -> applied c ^ " ≡ true") (p.conditions @ [ p.conclusion ])) in
  let parts g = let p = premises g in List.map declare (p.conditions @ [ p.conclusion ]) in
  match all with
  | _ when conditions > 0 && (inductive members || rules <> []) && List.for_all (fun s -> count s = conditions) split ->
    let claim (g : func) = Premises.given g.name in
    let functions = List.concat_map (fun m -> parts m.func) members in
    let last = Printf.sprintf "pub %s : %s\n%s = %s" name statement (apply name) (Premises.whole (premises f) (apply (claim f))) in
    { text = functions @ [ block ~conditions ~claim ~entry:(fun _ call -> call) ~public:false given; last ]; compares = None }
  | Some { family; _ } :: _ when (inductive members || rules <> [] || used) && List.for_all Option.is_some all ->
    let claim (g : func) = equation g.name in
    let conclusion g = let s = Option.get (Rewriting.sides g) in Printf.sprintf "%s ≡ %s" (applied s.left) (applied s.right) in
    let entry g call = match Rewriting.direction (Option.get (Rewriting.sides g)) with Forward -> call | Backward -> Rewriting.reversed ^ call in
    let definitions = List.concat_map (fun s -> let s = Option.get s in Rewriting.[ declare s.left; declare s.right ]) all in
    let last = Printf.sprintf "pub %s : %s\n%s = %s _ _ (%s)" name statement (apply name) (agrees family) (apply (claim f)) in
    { text = definitions @ [ block ~claim ~entry ~public:false conclusion; last ]; compares = Some family }
  | _ ->
    let claim (g : func) = if g == f then name else part g.name in
    let definitions = List.map (fun m -> declare { m.func with public = false }) (List.tl members) in
    let proof = block ~claim ~entry:(fun _ call -> call) ~public:true (fun g -> applied g ^ " ≡ true") in
    let last =
      if not used then []
      else if conditions > 0 then begin
        let hypotheses = List.init conditions (Text.indexed "h") in
        let own = Premises.given f.name in
        let head = Printf.sprintf "%s : %s" own (String.concat " → " (binders f @ [ given f ])) in
        parts f @ [ Printf.sprintf "%s\n%s = %s" head (String.concat " " (apply own :: hypotheses)) (Premises.applied (premises f) (Printf.sprintf "(%s)" (apply name)) hypotheses) ]
      end
      else
        let whole = { f with name = "left₀" ^ f.name; public = false; check = None } in
        let head = Printf.sprintf "%s : %s" (equation f.name) (String.concat " → " (binders f @ [ applied whole ^ " ≡ true" ])) in
        [ declare whole; Printf.sprintf "%s\n%s = %s" head (apply (equation f.name)) (apply name) ] in
    { text = definitions @ [ proof ] @ last; compares = None }
