(* A loop inside another expression becomes a function of its own.

   In [String.length (String.map upper s)] the array that the loop makes is used on the spot. Vox
   proves things about a loop as the whole body of a function, and other functions can use what
   that one makes, see [makes]. So the loop moves to a function next to its own, which takes the
   variables that the loop uses. It runs at the same place and with the same values as before.

   A search or a fold becomes a function that calls itself with the next position. Then an answer
   such as [String.exists is_dash s] can be used like that of any other recursive function. This is
   also done for the whole body of a function that others call, or that is a property.

   Each element has to be safe for every value of these variables. What a test around the loop
   says about them isn't known there. *)
open Program

(* What a message calls such a function: the loop, the search or the fold in [f]. No function of the
   source has this identifier. *)
let prefix = "apart."
let word (f : func) = List.find_opt (fun word -> f.uid = prefix ^ word) [ "loop"; "search"; "fold" ]

(* Only a variable with a value can be passed on. *)
let movable (_, ty) = match ty with Arrow _ | Capability _ -> false | _ -> true

(* The names of the variables in a function, by slot. *)
let names (f : func) =
  let patterns = f.params @ List.map (fun c -> c.pattern) (all_cases f) @ List.concat_map bound (expressions f) in
  List.filter_map (fun p -> match p.shape with Bind { slot; name } -> Some (slot, name) | _ -> None) (List.concat_map inside patterns)

let make (e : expr) ty term = { e with term; ty }
let primitive e ?family ty name args = make e ty (Primitive { name; family; args; wraps = false })
let truth e value = make e bool (Make ({ family = "bool"; tag = string_of_bool value }, []))
let both e a b = primitive e bool "&&" [ a; b ]

(* Is [position] at least [from], and in the array? *)
let within e (t : traversal) ~from position =
  let compare_ name a b = primitive e ~family:"int" bool name [ a; b ] in
  both e (compare_ "<=" from position) (compare_ "<" position t.length)

(* What the callback computes at [position]. *)
let here e (t : traversal) position = make e t.body.ty (Let (t.index, position, t.body))

(* What a search for a position promises about its [answer]: the position is in the array, and
   passes the test. So it can be used to read the array. *)
let found e t ~zero ~slot answer =
  let place = make e int (Var slot) in
  let pattern shape pattern_type = { shape; pattern_type; pattern_span = e.span } in
  let case tag parts body =
    { pattern = pattern (Case { constructor = { family = "option"; tag }; parts; width = None }) answer.ty; guard = None; admitted = None; body } in
  make e bool (Match (answer,
    [ case "Some" [ pattern (Bind { slot; name = "position" }) int ] (both e (within e t ~from:zero place) (here e t place));
      case "None" [] (truth e true) ]))

(* The answer of a search or a fold from [position] on. [next] gives the one from another position. *)
let walk (e : expr) (t : traversal) ~position ~next =
  let zero = make e int (Integer Z.zero) in
  let inside = within e t ~from:zero position and here = here e t position in
  let after = primitive e int "+" [ position; make e int (Integer Z.one) ] in
  let constructor tag args = make e e.ty (Make ({ family = "option"; tag }, args)) in
  let found value = make e e.ty (If (here, value, next after None)) in
  let stepping, over =
    match t.operation, t.length.term with
    | Search Any, _ -> primitive e bool "||" [ here; next after None ], truth e false
    | Search All, _ -> both e here (next after None), truth e true
    | Search First_index, _ -> found (constructor "Some" [ position ]), constructor "None" []
    | Search First_item, Primitive { args = array :: _; _ } ->
      let item = primitive e (Fragment.element array.ty) "Iarray.get" [ array; position ] in
      found (constructor "Some" [ item ]), constructor "None" []
    | Fold { accumulator; _ }, _ ->
      let known = next position None in
      let step = make e e.ty (Let (accumulator, known, here)) in
      next after (Some step), known
    | _ -> invalid_arg "Loops_apart.walk" in
  make e e.ty (If (inside, stepping, over))

let declarations all =
  let funcs = functions all in
  let taken = ref (List.map (fun (f : func) -> f.name) funcs) in
  let rec fresh base n =
    let name = if n = 1 then base else base ^ string_of_int n in
    if List.mem name !taken then fresh base (n + 1) else (taken := name :: !taken; name) in
  let ruled = List.concat_map (fun (f : func) -> List.map (fun (_, r) -> r.predicate) f.rules) funcs in
  let called = List.concat_map (fun (f : func) -> if f.entry then [] else calls f) funcs in
  (* A rule about each element, or about each step of a fold, needs the loop as it is. *)
  let plain (kind, r) = match kind with Requires -> not r.universal | Ensures -> true | _ -> false in
  let used (f : func) = (f.check <> None || List.mem f.name called) && List.for_all plain f.rules && not (List.mem f.name ruled) in
  let apart (f : func) =
    let moved = ref [] and names = names f and next_slot = ref (unused_slot f) in
    let outer = Option.value f.inside ~default:f.name in
    let add ?(rules = []) ~word ~name ~recursive (e : expr) params body =
      let param i (slot, ty) =
        { shape = Bind { slot = i; name = Option.value (List.assoc_opt slot names) ~default:"position" }; pattern_type = ty; pattern_span = e.span } in
      let own =
        { f with name; uid = prefix ^ word; body = Expression (Callbacks.relative (List.map fst params) body); span = e.span; recursive;
                 inputs = List.map snd params; output = body.ty; params = List.mapi param params; optional = List.map (fun _ -> None) params;
                 labels = None; entry = false; check = None; law = None; rules; public = false; inside = Some outer; reach = Private;
                 gate = None; sites = [] } in
      moved := Callbacks.renumbered own :: !moved in
    let variable (e : expr) (slot, ty) = { e with term = Var slot; ty } in
    let move (e : expr) outside =
      let name = fresh (outer ^ "_loop") 1 in
      add ~word:"loop" ~name ~recursive:false e outside e;
      { e with term = Call (name, List.map (variable e) outside) } in
    let start (e : expr) t outside =
      let name = fresh (outer ^ "_walk") 1 in
      let slot () = let slot = !next_slot in next_slot := slot + 1; slot in
      let place = slot (), int in
      let word, known = match t.operation with Fold _ -> "fold", [ slot (), e.ty ] | _ -> "search", [] in
      let call position known = { e with term = Call (name, List.map (variable e) outside @ [ position ] @ known) } in
      let next position step =
        match t.operation, step with
        | Fold _, None -> variable e (List.hd known)
        | _ -> call position (Option.to_list step) in
      let rules =
        if t.operation <> Search First_index then [] else begin
          let predicate = fresh (outer ^ "_found") 1 and answer = slot (), e.ty in
          add ~word ~name:predicate ~recursive:false e (outside @ [ place; answer ])
            (found e t ~zero:{ e with term = Integer Z.zero; ty = int } ~slot:(slot ()) (variable e answer));
          (* It has the place of the function, as other rules that Vox finds. *)
          [ Ensures, { predicate; rule_file = None; rule_span = e.span; types = None; universal = false } ]
        end in
      add ~rules ~word ~name ~recursive:true e (outside @ [ place ] @ known) (walk e t ~position:(variable e place) ~next);
      let seed = match t.operation with Fold { seed; _ } -> [ seed ] | _ -> [] in
      call { e with term = Integer Z.zero; ty = int } seed in
    (* What the function itself uses, not what it starts with. *)
    let outside (e : expr) =
      match e.term with
      | Traverse ({ operation = Fold o; _ } as t) ->
        Callbacks.captured { e with term = Traverse { t with operation = Fold { o with seed = { o.seed with term = Pair [] } } } }
      | _ -> Callbacks.captured e in
    (* The loops inside of a loop move first, so what moves has only calls inside. *)
    let one (e : expr) =
      let outside = outside e in
      match e.term with
      | Traverse { operation = Tabulate | Fill { ranges = None; _ }; _ } when List.for_all movable outside -> move e outside
      | Traverse ({ operation = Search _ | Fold _; _ } as t) when List.for_all movable outside -> start e t outside
      | _ -> e in
    let rec inner e = one (map_children inner e) in
    let whole (e : expr) =
      match e.term with
      | Traverse { operation = Search _ | Fold _; _ } when used f -> inner e
      | Traverse _ -> map_children inner e
      | _ -> inner e in
    let body = match f.body with Expression e -> Expression (whole e) | body -> map_body inner body in
    List.rev_map (fun f -> Function_def f) !moved @ [ Function_def { f with body } ] in
  List.concat_map (function Function_def f -> apart f | d -> [ d ]) all
