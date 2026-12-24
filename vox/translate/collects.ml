(* Functions that collect a list along the way, as in

     let rec go acc l = match l with [] -> acc | x :: rest -> go (x :: acc) rest

   What [go] starts with only ends up behind the rest: [go acc l = go [] l @ acc]. The form of the
   function shows this, so nobody has to write the law. If [go] returns [List.rev acc] at the end,
   that is in front: [go acc l = List.rev acc @ go [] l]. *)
open Program

type ending = Behind | In_front of func  (* The function that reverses what was collected. *)
type t = { place : int; subject : int; ending : ending }  (* The arguments with the collected list and the other one. *)

let find ~appends (f : func) =
  let slots = List.map (fun p -> match p.shape with Bind { slot; _ } -> slot | _ -> -1) f.params in
  let collects (w : Joins.walk) place slot =
    let var slot (e : expr) = e.term = Var slot in
    (* [grown] has the variables with what was collected. *)
    let free grown e = not (List.exists (fun e -> match e.term with Var other -> other = w.rest || List.mem other grown | Call (name, _) -> name = f.name | _ -> false) (within e)) in
    let rec grows grown (e : expr) =
      match e.term with
      | Var other -> List.mem other grown
      | Make ({ tag = "::"; _ }, [ item; others ]) -> free grown item && grows grown others
      | If (test, a, b) -> free grown test && grows grown a && grows grown b
      | Let (p, value, body) -> Option.fold ~none:false ~some:(fun grown -> grows grown body) (name grown p value)
      | _ -> false
    and name grown p value =
      match p.shape with
      | Bind { slot; _ } when grows grown value -> Some (slot :: grown)
      | _ -> if free grown value then Some grown else None in
    let argument grown i e = if i = place then grows grown e else var (if i = w.subject then w.rest else List.nth slots i) e in
    let rec ends grown (e : expr) =
      match e.term with
      | Call (name, args) when name = f.name -> List.for_all Fun.id (List.mapi (argument grown) args)
      | If (test, a, b) -> free grown test && ends grown a && ends grown b
      | Let (p, value, body) -> Option.fold ~none:false ~some:(fun grown -> ends grown body) (name grown p value)
      | _ -> false in
    let reverses (r : func) =
      match Joins.walk r with
      | Some walk -> List.exists (function Joins.Reversed _ -> true | _ -> false) (Joins.kinds ~appends r walk)
      | None -> false in
    let ending functions =
      match w.base.term with
      | Var other when other = slot -> Some Behind
      | Call (name, [ e ]) when var slot e ->
        Option.map (fun r -> In_front r) (List.find_opt (fun (r : func) -> r.name = name && r.arity = 0 && reverses r) functions)
      | _ -> None in
    fun functions -> if ends [ slot ] w.step then Option.map (fun ending -> { place; subject = w.subject; ending }) (ending functions) else None in
  fun functions ->
    match Joins.walk f with
    | Some w when f.recursive && f.arity = 0 ->
      let candidate i ty = if i <> w.subject && ty = f.output then collects w i (List.nth slots i) functions else None in
      List.find_map Fun.id (List.mapi candidate f.inputs)
    | _ -> None

(* The two laws of [f], as rules with their proofs. *)
let laws ~types (f : func) { place; subject; ending } ((append : func), first) =
  let join a b = Text.app append.name (if first = 0 then [ a; b ] else [ b; a ]) in
  let inputs = Joins.input_binders f in
  let others = List.filteri (fun i _ -> i <> place && i <> subject) inputs in
  let call collected list = Text.app f.name (Joins.at subject list (List.map (fun x -> x, ()) (Joins.at place collected inputs))) in
  let ty = f.output and list = List.nth f.inputs subject in
  let item = match ty with Data (_, [ item ]) -> item | _ -> invalid_arg "Collects.laws" in
  let start = "start₀" ^ f.name and more = "more₀" ^ f.name and split = "split₀" ^ f.name in
  let head name = String.concat " " (name :: List.map fst others) in
  let law name binders left right =
    Printf.sprintf "%s : %s → %s ≡ %s" name (String.concat " " (List.map Joins.binder (others @ binders))) left right in
  let nil = "nil₀" ^ append.name and assoc = "assoc₀" ^ append.name in
  (* A test inside goes to the front. *)
  let moved = if List.exists Joins.tests (expressions f) then
      Joins.lift f place :: Joins.lift append 0 :: Joins.lift append 1 :: (match ending with In_front r -> [ Joins.lift r 0 ] | Behind -> [])
    else [] in
  let simp rules = "Prim.simp " ^ Text.product (rules @ assoc :: moved) in
  let whole collected = match ending with
    | Behind -> join (call "[]" "l₀") collected
    | In_front r -> join (Text.app r.name [ collected ]) (call "[]" "l₀") in
  let base = match ending with Behind -> "refl" | In_front _ -> "Prim.simp " ^ nil in
  let first_law =
    String.concat "\n"
      [ law start [ "a₀", ty; "l₀", list ] (call "a₀" "l₀") (whole "a₀");
        Printf.sprintf "%s a₀ [] = %s" (head start) base;
        Printf.sprintf "%s a₀ (x₀ ∷ l₀) = %s" (head start)
          (simp [ Printf.sprintf "(λ (y₀ : %s) (b₀ : %s). %s (y₀ ∷ b₀) l₀)" (Spelling.ty item) (Spelling.ty ty) (head start); Printf.sprintf "(%s a₀ l₀)" (head start) ]);
        "";
        (* With any list in place of [y₀ ∷ a₀] this rule would never end. *)
        law more [ "y₀", item; "a₀", ty; "l₀", list ] (call "(y₀ ∷ a₀)" "l₀") (whole "(y₀ ∷ a₀)");
        Printf.sprintf "%s y₀ a₀ l₀ = %s (y₀ ∷ a₀) l₀" (head more) (head start) ] in
  let into = append.name :: (match ending with In_front r -> [ r.name ] | Behind -> []) in
  let arguments = List.filter (fun i -> i <> place && i <> subject) (List.mapi (fun i _ -> i) f.inputs) in
  let rule name from = { Rewriting.entry = name; fill = Joins.fill ~types f name arguments; from; into; role = Plain; stated = false } in
  let a = call "[]" "a₀" and b = call "[]" "b₀" in
  let second (other, first) =
    let together = Text.app other.name (if first = 0 then [ "a₀"; "b₀" ] else [ "b₀"; "a₀" ]) in
    let name = split ^ "₀" ^ other.name in
    let both, base = match ending with Behind -> join b a, "Prim.simp " ^ nil | In_front _ -> join a b, "refl" in
    rule name [ f.name; other.name ],
    String.concat "\n"
      [ law name [ "a₀", list; "b₀", list ] (call "[]" together) both;
        Printf.sprintf "%s [] b₀ = %s" (head name) base;
        Printf.sprintf "%s (x₀ ∷ l₀) b₀ = %s" (head name) (simp [ Printf.sprintf "(%s l₀ b₀)" (head name); Text.app more (List.map fst others) ]) ] in
  fun appends -> (rule more [ f.name ], first_law) :: List.map second (List.filter (fun ((g : func), _) -> List.hd g.inputs = list) appends)

(* A function that puts two lists of this type together, for a module that has none. *)
let own_append i ty span =
  let item = match ty with Data (_, [ item ]) -> item | _ -> invalid_arg "Collects.own_append" in
  let name = Text.indexed "append₀" i in
  let bind slot x pattern_type = { shape = Bind { slot; name = x }; pattern_type; pattern_span = span } in
  let make ty term = { term; ty; span } in
  let constructor tag = { family = "list"; tag } in
  let case tag parts body =
    { pattern = { shape = Case { constructor = constructor tag; parts; width = None }; pattern_type = ty; pattern_span = span }; guard = None; admitted = None; body } in
  let again = make ty (Call (name, [ make ty (Var 3); make ty (Var 1) ])) in
  let body =
    make ty (Match (make ty (Var 0), [ case "[]" [] (make ty (Var 1)); case "::" [ bind 2 "x" item; bind 3 "rest" ty ] (make ty (Make (constructor "::", [ make item (Var 2); again ]))) ])) in
  name, [ bind 0 "a" ty; bind 1 "b" ty ], body

let appends functions =
  List.filter_map (fun (g : func) -> if g.arity = 0 then Option.map (fun first -> g, first) (Rewriting.appends g) else None) functions

(* The functions that a module lacks for these laws. *)
let lacking functions =
  let known = appends functions in
  let own found (f : func) =
    let ty = f.output in
    if List.exists (fun ((g : func), _) -> g.output = ty) (known @ found) then found
    else
      let name, params, body = own_append (List.length found) ty f.span in
      let g = { f with name; uid = name; inputs = [ ty; ty ]; params; body = Expression body; recursive = true; labels = None; optional = [ None; None ];
                       check = None; law = None; rules = []; public = false; inside = None; generic = None; gate = None; sites = [] } in
      if find ~appends:[ g, 0 ] f functions = None then found else found @ [ g, 0 ] in
  List.map fst (List.fold_left own [] (List.filter (fun (f : func) -> match f.output with Data ("list", [ _ ]) -> f.recursive | _ -> false) functions))

(* The laws of [f], if it collects a list. *)
let rules ~functions ~types (f : func) =
  let appends = appends functions in
  match List.find_opt (fun ((g : func), _) -> g.output = f.output) appends with
  | Some one when Rewriting.appends f = None -> Option.fold ~none:[] ~some:(fun c -> laws ~types f c one appends) (find ~appends f functions)
  | _ -> []
