(* Functions that carry a truth value along a list, as in

     let rec go found l = match l with [] -> found | x :: rest -> go (found || p x) rest

   Once it is true it stays true, so [go found l = (found || go false l)]. With [&&] it is the same
   the other way around. The form of the function shows this, so nobody has to write the law. *)
open Program

(* [stays] is the value that never changes again. *)
type t = { place : int; subject : int; stays : bool; passed : expr Carried.ways; item : Joins.item }

(* If the variables in [carried] are [stays], is this too, whatever the others are? *)
let rec kept ~stays carried (e : expr) =
  match e.term with
  | Var slot -> List.mem slot carried
  | Make ({ family = "bool"; tag }, []) -> tag = string_of_bool stays
  | Primitive { name = ("&&" | "||") as name; args = [ a; b ]; _ } ->
    let a = kept ~stays carried a and b = kept ~stays carried b in
    if (name = "||") = stays then a || b else a && b
  | If (test, a, b) when kept ~stays carried test -> kept ~stays carried (if stays then a else b)
  | If (_, a, b) -> kept ~stays carried a && kept ~stays carried b
  | Let ({ shape = Bind { slot; _ }; _ }, value, body) -> kept ~stays (if kept ~stays carried value then slot :: carried else carried) body
  | _ -> false

let find (f : func) =
  let carries (w : Joins.walk) place =
    let slot = Carried.slot f place in
    match w.base.term = Var slot, w.item, Carried.passed f w place with
    | true, Some item, Some passed ->
      let fits stays = List.for_all (kept ~stays [ slot ]) (Carried.all passed) in
      Option.map (fun stays -> { place; subject = w.subject; stays; passed; item }) (List.find_opt fits [ true; false ])
    | _ -> None in
  match Joins.walk f with
  | Some w when f.recursive && f.arity = 0 && f.output = bool ->
    List.find_map Fun.id (List.mapi (fun i ty -> if i <> w.subject && ty = bool then carries w i else None) f.inputs)
  | _ -> None

(* The same with [value] for the variable, and without the tests that this settles. AnTT's laws about
   truth values also turn [if a then true else false] into [a]. *)
let rec shorten ~slot ~value (e : expr) =
  let short = shorten ~slot ~value in
  let known b = { e with ty = bool; term = Make ({ family = "bool"; tag = string_of_bool b }, []) } in
  let settled b (e : expr) = e.term = (known b).term in
  match e.term with
  | Var other when other = slot -> known value
  | Primitive ({ name = ("&&" | "||") as name; args = [ a; b ]; _ } as p) ->
    let a = short a and b = short b and stays = name = "||" in
    if settled stays a || settled stays b then known stays
    else if settled (not stays) a then b
    else if settled (not stays) b then a
    else { e with term = Primitive { p with args = [ a; b ] } }
  | If (test, a, b) ->
    let test = short test and a = short a and b = short b in
    if settled true test || a = b then a else if settled false test then b
    else if settled true a && settled false b then test
    else { e with term = If (test, a, b) }
  | Let (p, value, body) -> { e with term = Let (p, short value, short body) }
  | _ -> e

(* The laws of [f], as rules with their proofs. [define] writes a function. *)
let laws ~types ~define ~appends (f : func) { place; subject; stays; passed; item } =
  let always = string_of_bool stays and start = string_of_bool (not stays) in
  let operator = if stays then "||" else "&&" in
  let connect a b = Printf.sprintf "(%s %s %s)" a operator b in
  let inputs = Joins.input_binders f in
  let arguments = List.filter (fun i -> i <> place && i <> subject) (List.mapi (fun i _ -> i) f.inputs) in
  let others = List.map (List.nth inputs) arguments in
  let call flag list = Text.app f.name (Joins.at subject list (List.map (fun x -> x, ()) (Joins.at place flag inputs))) in
  let list = List.nth f.inputs subject and item_type = item.item_type in
  let own prefix = prefix ^ f.name in
  let head name rest = String.concat " " ((name :: List.map fst others) @ rest) in
  let law name binders left right =
    Printf.sprintf "%s : %s → %s ≡ %s" name (String.concat " " (List.map Joins.binder (others @ binders))) left right in
  (* What each call passes on if it gets [start], as a function of the element. *)
  let test name (e : expr) =
    let make ty term = { e with term; ty } in
    let bind slot name ty = { shape = Bind { slot; name }; pattern_type = ty; pattern_span = e.span } in
    let flag = bind (Carried.slot f place) "flag" bool in
    let body = make bool (Let (flag, make bool (Make ({ family = "bool"; tag = start }, [])), e)) in
    let params = List.map (List.nth f.params) arguments @ [ bind item.item_slot "x" item_type ] in
    { f with name; uid = name; inputs = List.map snd others @ [ item_type ]; params; body = Expression body; recursive = false; labels = None;
      optional = List.map (fun _ -> None) params; public = false; inside = None; generic = None } in
  let next = ref 0 in
  let passed = Carried.map (fun (e : expr) ->
    if e.term = Var (Carried.slot f place) then `Same
    else if e.term = Make ({ family = "bool"; tag = always }, []) then `Always
    else begin
      incr next;
      `Test (test (Printf.sprintf "test₀%s₀%d" f.name !next) e, test (Printf.sprintf "short₀%s₀%d" f.name !next) (shorten ~slot:(Carried.slot f place) ~value:(not stays) e))
    end) passed in
  let tests = List.concat_map (function `Test (g, short) -> [ g; short ] | _ -> []) (Carried.all passed) in
  let tested (g : func) = Printf.sprintf "(%s)" (head g.name [ "x₀" ]) in
  let stays_ = own "stays₀" and begins = own "begins₀" in
  let x = "x₀", item_type and l = "l₀", list in
  let first =
    List.map define tests
    @ [ Printf.sprintf "%s\n%s = refl\n%s = Prim.simp ((%s), %s)" (law stays_ [ l ] (call always "l₀") always) (head stays_ [ "[]" ])
          (head stays_ [ "(x₀ ∷ l₀)" ]) (head stays_ [ "l₀" ]) Induction.laws;
        (let line flag proof = head begins [ flag; "l₀" ] ^ " = " ^ proof in
         String.concat "\n" [ law begins [ "c₀", bool; l ] (call "c₀" "l₀") (connect "c₀" (call start "l₀")); line always (head stays_ [ "l₀" ]); line start "refl" ]) ] in
  let rule name from = { Rewriting.entry = name; from; into = []; role = Plain; stated = false; fill = Joins.fill ~types f name arguments } in
  (* For any truth value this rule would never end. *)
  let step (g : func) =
    let name = "goes₀" ^ g.name in
    rule name [ f.name ], Printf.sprintf "%s\n%s = %s" (law name [ x; l ] (call (tested g) "l₀") (connect (tested g) (call start "l₀"))) (head name [ "x₀"; "l₀" ]) (head begins [ tested g; "l₀" ]) in
  (* If a test has been computed, AnTT can't see which element it is about. The list still shows it. *)
  let after = own "after₀" in
  let after_code = Printf.sprintf "abbrev %s : %s → %s\n%s [] = []\n%s (x₀ ∷ l₀) = l₀" after (Spelling.ty list) (Spelling.ty list) after after in
  let shown (g : func) =
    let name = "shown₀" ^ g.name and opens = "opens₀" ^ g.name and first = "first₀" ^ g.name in
    let type_ = String.concat " → " (List.map (fun (_, ty) -> Spelling.ty ty) (others @ [ l ])) in
    let item = Printf.sprintf "(%s)" (head first [ "l₀" ]) and after = Printf.sprintf "(%s l₀)" after in
    let rule name = { (rule name [ f.name ]) with fill = Joins.fill ~opened:subject ~types f name (arguments @ [ subject ]) } in
    let whole = match passed with
      | Last (`Test (only, _)) when only == g ->
        [ rule opens, Printf.sprintf "%s\n%s = refl\n%s = %s" (law opens [ l ] (call start "l₀") (connect item (call start after)))
            (head opens [ "[]" ]) (head opens [ "(x₀ ∷ l₀)" ]) (head begins [ tested g; "l₀" ]) ]
      | _ -> [] in
    (rule name,
    String.concat "\n"
      [ Printf.sprintf "abbrev %s : %s → Bool" first type_; head first [ "[]" ] ^ " = " ^ start; Printf.sprintf "%s = %s" (head first [ "(x₀ ∷ l₀)" ]) (tested g);
        "";
        law name [ l ] (call item after) (connect item (call start after)); Printf.sprintf "%s = %s" (head name [ "l₀" ]) (head begins [ item; after ]) ]) :: whole in
  let either = own "either₀" in
  let either_code =
    let given = Printf.sprintf "(h₀ : a₀ ≡ %s) (k₀ : b₀ ≡ %s)" (connect "c₀" "w₀") (connect "d₀" "w₀") in
    let line value proof = Printf.sprintf "%s %s a₀ b₀ c₀ d₀ w₀ h₀ k₀ = %s" either value proof in
    String.concat "\n"
      [ Printf.sprintf "%s : (t₀ a₀ b₀ c₀ d₀ w₀ : Bool) %s → (cond t₀ a₀ b₀) ≡ %s" either given (connect "(cond t₀ c₀ d₀)" "w₀"); line "false" "k₀"; line "true" "h₀" ] in
  (* [f] of a list and more. The proof goes through [f] the way that it does, and then it only
     matters if what it passes on is true. *)
  let split ((append : func), first) =
    let join a b = Text.app append.name (if first = 0 then [ a; b ] else [ b; a ]) in
    let name = Printf.sprintf "split₀%s₀%s" f.name append.name in
    let whole flag = Printf.sprintf "%s ≡ %s" (call flag (join "l₀" "b₀")) (connect (call flag "l₀") (call start "b₀")) in
    let any = "any₀" ^ name and rest = Printf.sprintf "(%s)" (head name [ "l₀"; "b₀" ]) in
    let rec proof = function
      | Carried.Last `Same -> rest
      | Last way ->
        let flag = match way with `Test (g, _) -> tested g | _ -> always in
        Printf.sprintf "(%s)" (head any [ flag; "l₀"; "b₀"; rest ])
      | Either (a, b) -> Text.app either [ "_"; "_"; "_"; "_"; "_"; "_"; proof a; proof b ] in
    let binders = List.map Joins.binder in
    let rule = rule name [ f.name; append.name ] in
    [ rule,
      String.concat "\n"
        [ Printf.sprintf "%s : %s → %s" any (String.concat " " (binders (others @ [ "c₀", bool; l; "b₀", list ]) @ [ Printf.sprintf "(h₀ : %s)" (whole start) ])) (whole "c₀");
          head any [ start; "l₀"; "b₀"; "h₀" ] ^ " = h₀";
          Printf.sprintf "%s = Prim.simp (%s)" (head any [ always; "l₀"; "b₀"; "h₀" ]) (head stays_ []);
          "";
          law name [ "a₀", list; "b₀", list ] (call start (join "a₀" "b₀")) (connect (call start "a₀") (call start "b₀"));
          head name [ "[]"; "b₀" ] ^ " = refl"; Printf.sprintf "%s = %s" (head name [ "(x₀ ∷ l₀)"; "b₀" ]) (proof passed) ];
      { rule with fill = Joins.fill ~opened:subject ~types f name (arguments @ [ subject ]) }, "" ] in
  let appends = List.filter (fun ((g : func), _) -> List.hd g.inputs = list) appends in
  (rule stays_ [ f.name ], String.concat "\n\n" (first @ [ after_code; either_code ])) :: List.map step tests @ List.concat_map shown tests @ List.concat_map split appends

let rules ~functions ~types ~define (f : func) =
  Option.fold ~none:[] ~some:(laws ~types ~define ~appends:(Collects.appends functions) f) (find f)
