(* What a function on lists does with [a @ b].

   [List.map f (a @ b) = List.map f a @ List.map f b] holds for every function that goes through its
   list once and only adds something in front of the rest. The form of the function shows this, so
   nobody has to write the law. [for_all] joins with [&&], [mem] with [||], and [rev] with [@] the
   other way around. *)
open Program

type kind = In_order of func | Reversed of func | All | Any  (* The first two have the append of the answers. *)

(* A function that calls itself once for the rest, with its other arguments unchanged. *)
type walk = { subject : int; base : expr; step : expr; rest : int; item : item option }

(* The variable for the first element, if it has no other pattern. *)
and item = { item_slot : int; item_type : ty }

let walk (f : func) =
  let slots = List.map (fun p -> match p.shape with Bind { slot; _ } -> slot | _ -> -1) f.params in
  let cases = match f.body with
    | Expression { term = Match ({ term = Var slot; _ }, cases); _ } -> Option.map (fun i -> i, cases) (List.find_index (( = ) slot) slots)
    | Function_cases cases -> Some (List.length f.params, cases)
    | Expression _ -> None in
  match cases with
  | Some (subject, [ { pattern = { shape = Case { constructor = { tag = "[]"; _ }; _ }; _ }; guard = None; body = base; _ };
                     { pattern = { shape = Case { parts = [ x; { shape = Bind { slot = rest; _ }; _ } ]; _ }; _ }; guard = None; body = step; _ } ]) ->
    let item = match x.shape with Bind { slot; _ } -> Some { item_slot = slot; item_type = x.pattern_type } | _ -> None in
    Some { subject; base; step; rest; item }
  | _ -> None

let truth e = match e.term with Make ({ family = "bool"; tag }, []) -> Some (tag = "true") | _ -> None

let kinds ~appends (f : func) { subject; base; step; rest; _ } =
  let slot i = match List.nth_opt f.params i with Some { shape = Bind { slot; _ }; _ } -> slot | _ -> -1 in
  let again e = match e.term with
    | Call (name, args) when name = f.name -> List.for_all Fun.id (List.mapi (fun i arg -> arg.term = Var (if i = subject then rest else slot i)) args)
    | _ -> false in
  let free e = not (List.exists (fun e -> match e.term with Var slot -> slot = rest | Call (name, _) -> name = f.name | _ -> false) (within e)) in
  (* Does every way through the step end with the call for the rest? [also] has the other ends. *)
  let rec ends also e =
    again e || also (ends also) e || (match e.term with If (test, a, b) -> free test && ends also a && ends also b | _ -> false) in
  let empty = match base.term with Make ({ tag = "[]"; _ }, []) -> true | _ -> false in
  let joined (append, first) e = match e.term with
    | Call (name, [ a; b ]) when name = append.name -> Some (if first = 0 then a, b else b, a)
    | _ -> None in
  let list ((append, _) as one) =
    let in_order ends e = match e.term, joined one e with
      | Make ({ tag = "::"; _ }, [ item; others ]), _ -> free item && ends others
      | _, Some (front, back) -> free front && ends back
      | _ -> false in
    let reversed ends e = match joined one e with Some (front, back) -> ends front && free back | None -> false in
    if not empty || List.hd append.inputs <> f.output then []
    else if ends in_order step then [ In_order append ]
    else if ends reversed step then [ Reversed append ]
    else [] in
  let connects name value ends e = truth e = Some value || match e.term with
    | Primitive { name = other; args = [ a; b ]; _ } when other = name -> free a && ends b
    | _ -> false in
  match truth base with
  | Some true when ends (connects "&&" false) step -> [ All ]
  | Some false when ends (connects "||" true) step -> [ Any ]
  | _ -> List.concat_map list appends

let input_binders (f : func) = List.mapi (fun i ty -> Text.indexed "p" i, ty) f.inputs
let binder (x, ty) = Printf.sprintf "(%s : %s)" x (Spelling.ty ty)
let at i text = List.mapi (fun j (p, _) -> if j = i then text else p)

(* Some value of a type. [types] are those that the module declares. *)
let rec value ?(outer = []) types ty =
  if List.mem ty outer then None
  else
    let all parts =
      let values = List.map (value ~outer:(ty :: outer) types) parts in
      if List.mem None values then None else Some (List.map Option.get values) in
    match ty with
    | Tuple parts -> Option.map Text.product (all parts)
    | Data ("bool", _) -> Some "false"
    | _ ->
      let make (tag, parts) = Option.map (Spelling.make tag) (all parts) in
      Option.bind (Layouts.constructors [ types ] ty) (List.find_map make)

(* Does the function only pass this argument on to itself? *)
let ignores (f : func) i =
  let slot = match List.nth_opt f.params i with Some { shape = Bind { slot; _ }; _ } -> slot | _ -> -1 in
  let var (e : expr) = e.term = Var slot in
  let uses = List.filter var (expressions f) in
  let passed e = match e.term with
    | Call (name, args) when name = f.name -> (match List.nth_opt args i with Some arg when var arg -> true | _ -> false)
    | _ -> false in
  slot >= 0 && List.compare_lengths uses (List.filter passed (expressions f)) = 0

let most_choices = 4

(* How to write a law of [f] in a list of rules. Its first binders are these arguments of [f]. AnTT
   can't find an argument that nothing depends on by looking at a call, and it can miss a pair of
   which it only sees the parts. So take one of the
   property's own arguments with its type, or else any value. A law of a list that isn't empty needs
   one, at [opened]. If AnTT has computed a test of the element, it can't see the others either. *)
let fill ?opened ~types (f : func) name arguments =
  let ty i = List.nth f.inputs i and name_ i = Text.indexed "p" i in
  let pair i = match ty i with Tuple _ -> true | _ -> false in
  if opened = None && not (List.exists (fun i -> ignores f i || pair i) arguments) then None
  else
    let write values =
      let choices i =
        let own = List.filter_map (fun (other, text) -> if other = ty i then Some text else None) values in
        if opened = Some i then List.filter (String.starts_with ~prefix:"(") own
        else if not (ignores f i) then name_ i :: (if pair i || opened <> None then List.sort_uniq compare own else [])
        else
          match own, value types (ty i) with
          | [], Some any -> [ any ]
          | [], None -> [ name_ i ]
          | own, _ -> List.sort_uniq compare own in
      let calls = List.fold_right (fun i rest -> List.concat_map (fun one -> List.map (List.cons one) rest) (choices i)) arguments [ [] ] in
      let write call =
        let left = List.filter (fun i -> List.mem (name_ i) call) arguments in
        let call = Text.app name call in
        if left = [] then call else Printf.sprintf "(λ %s. %s)" (String.concat " " (List.map (fun i -> binder (name_ i, ty i)) left)) call in
      List.map write (List.filteri (fun i _ -> i < most_choices) calls) in
    Some write

(* An equation that computes as soon as [c₀] is known. *)
let by_truth name binders left right =
  let line value = String.concat " " (name :: value :: List.map fst binders) ^ " = refl" in
  Printf.sprintf "%s : %s → %s ≡ %s\n%s\n%s" name (String.concat " " ("(c₀ : Bool)" :: List.map binder binders)) left right (line "false") (line "true")

let tests e = match e.term, e.ty with If _, Data ("list", _) -> true | _ -> false

(* [f (if c then a else b) = if c then f a else f b], for each list that [f] gets. With a function such
   as [List.filter] in the module, a test can end up there. *)
let lift (f : func) i = Printf.sprintf "lift₀%s₀%d" f.name i

(* Inside [if c then a else b], a second [if c] is settled. *)
let settled (f : func) =
  let u = "u₀", f.output and v = "v₀", f.output and w = "w₀", f.output in
  let law side left right =
    let name = side ^ f.name in
    { Rewriting.entry = name; from = [ f.name ]; into = []; role = Lifts; stated = false; fill = None }, by_truth name [ u; v; w ] left right in
  [ law "again₀" "(cond c₀ (cond c₀ u₀ v₀) w₀)" "(cond c₀ u₀ w₀)"; law "other₀" "(cond c₀ u₀ (cond c₀ v₀ w₀))" "(cond c₀ u₀ w₀)" ]

let lifts ~functions (f : func) =
  let law i ty =
    let inputs = input_binders f in
    let applied list = Text.app f.name (at i list inputs) in
    let binders = List.filteri (fun j _ -> j <> i) inputs @ [ "u₀", ty; "v₀", ty ] in
    { Rewriting.entry = lift f i; from = [ f.name ]; into = []; role = Lifts; stated = false; fill = None },
    by_truth (lift f i) binders (applied "(cond c₀ u₀ v₀)") (Printf.sprintf "cond c₀ %s %s" (applied "u₀") (applied "v₀")) in
  if f.recursive && f.arity = 0 && f.check = None && List.exists (fun g -> List.exists tests (expressions g)) functions then
    match List.concat (List.mapi (fun i ty -> match ty with Data ("list", _) -> [ law i ty ] | _ -> []) f.inputs) with
    | [] -> []
    | laws -> laws @ settled f
  else []

(* That a second way to put lists together, such as [@] next to one's own function, is the same as
   the first one. *)
let twins ~functions =
  let appends = List.filter (fun (f : func) -> f.arity = 0 && Rewriting.appends f <> None) functions in
  let twin (f : func) =
    match List.find_opt (fun (g : func) -> g.inputs = f.inputs) appends with
    | Some g when g != f ->
      let name = "twin₀" ^ f.name and ty = List.hd f.inputs in
      let join (g : func) a b = Text.app g.name (if Rewriting.appends g = Some 0 then [ a; b ] else [ b; a ]) in
      Some ({ Rewriting.entry = name; from = [ f.name ]; into = [ g.name ]; role = Plain; stated = false; fill = None },
            Printf.sprintf "%s : %s %s → %s ≡ %s\n%s [] b₀ = refl\n%s (x₀ ∷ l₀) b₀ = Prim.simp (%s l₀ b₀)" name (binder ("a₀", ty)) (binder ("b₀", ty))
              (join f "a₀" "b₀") (join g "a₀" "b₀") name name name)
    | _ -> None in
  List.filter_map twin appends

(* The laws of [f], for each append of its lists, as rules with their proofs. *)
let rules ~functions ~types (f : func) =
  let appends = List.filter_map (fun (g : func) -> Option.map (fun first -> g, first) (Rewriting.appends g)) functions in
  let appends = List.filter (fun ((g : func), _) -> g.arity = 0) appends in
  let law { subject; _ } ((append : func), first) kind =
    let join (g : func) first a b = Text.app g.name (if first = 0 then [ a; b ] else [ b; a ]) in
    let connect a b = match kind with
      | In_order g -> join g (List.assq g appends) a b
      | Reversed g -> join g (List.assq g appends) b a
      | All -> Printf.sprintf "(%s && %s)" a b
      | Any -> Printf.sprintf "(%s || %s)" a b in
    let name = Printf.sprintf "join₀%s₀%s" f.name append.name in
    let inputs = input_binders f in
    let others = List.filteri (fun i _ -> i <> subject) inputs in
    let applied list = Text.app f.name (at subject list inputs) in
    let head = String.concat " " (name :: List.map fst others) in
    let own prefix = prefix ^ name in
    (* These never change an order, as the general laws about Booleans do. *)
    let truths () =
      let u = "u₀", f.output and v = "v₀", f.output and w = "w₀", f.output in
      [ own "group₀", by_truth (own "group₀") [ u; v ] (connect (connect "c₀" "u₀") "v₀") (connect "c₀" (connect "u₀" "v₀"));
        own "apart₀", by_truth (own "apart₀") [ u; v; w ] (connect "(cond c₀ u₀ v₀)" "w₀") (Printf.sprintf "cond c₀ %s %s" (connect "u₀" "w₀") (connect "v₀" "w₀")) ] in
    let base, others_first, helpers, into = match kind with
      | In_order g | Reversed g ->
        let moved = if List.exists tests (expressions f) then [ lift g 0; lift g 1 ] else [] in
        (match kind with Reversed _ -> Printf.sprintf "Prim.simp (nil₀%s)" g.name | _ -> "refl"), [], ("assoc₀" ^ g.name) :: moved, [ g.name ]
      | All | Any -> let laws = truths () in "refl", List.map snd laws, List.map fst laws, [] in
    let binders = String.concat " " (List.map binder (others @ List.map (fun x -> x, List.nth f.inputs subject) [ "a₀"; "b₀" ])) in
    let a = applied "a₀" and b = applied "b₀" in
    let type_ name right = Printf.sprintf "%s : %s → %s ≡ %s" name binders (applied (join append first "a₀" "b₀")) right in
    let proof = Printf.sprintf "%s [] b₀ = %s\n%s (x₀ ∷ l₀) b₀ = Prim.simp %s" head base head (Text.product (Printf.sprintf "(%s l₀ b₀)" head :: helpers)) in
    let arguments = List.filter (( <> ) subject) (List.mapi (fun i _ -> i) f.inputs) in
    let rule name role = { Rewriting.entry = name; fill = fill ~types f name arguments; from = [ f.name; append.name ]; into; role; stated = false } in
    (* AnTT can put the two halves in the wrong order if it shows a function on one side and its cases
       on the other. *)
    let turned swap =
      let name = own "turned₀" in
      let left = String.concat " " (name :: List.map fst others @ [ "a₀"; "b₀" ]) in
      rule name Turned, Printf.sprintf "%s\n%s = Prim.simp (%s a₀ b₀) (%s %s %s)" (type_ name (connect b a)) left head swap a b in
    (rule name Plain, String.concat "\n\n" (others_first @ [ type_ name (connect a b) ^ "\n" ^ proof ]))
    :: (match kind with All -> [ turned (Induction.swap "&&") ] | Any -> [ turned (Induction.swap "||") ] | In_order _ | Reversed _ -> []) in
  match walk f with
  | Some w when f.recursive && f.arity = 0 && Rewriting.appends f = None ->
    let own = List.filter (fun ((g : func), _) -> List.hd g.inputs = List.nth f.inputs w.subject) appends in
    let kinds = kinds ~appends f w in
    (* If the answers can go together with several functions, take the one for the argument. *)
    let kind (append, _) = match List.find_opt (( = ) (In_order append)) kinds, kinds with Some _ as one, _ -> one | None, first :: _ -> Some first | None, [] -> None in
    List.concat_map (fun append -> Option.fold ~none:[] ~some:(law w append) (kind append)) own
  | _ -> []
