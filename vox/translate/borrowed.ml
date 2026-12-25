(* A property as the rule of a function.

     let rec turns a b = match a with [] -> b | x :: rest -> x :: turns b rest
     let keeps k a b = List.mem k (turns a b) = (List.mem k a || List.mem k b) [@@vox.check]

   [turns] ends because the two lists together get shorter. No proof about [keeps] can look inside
   such a function, but [turns] can promise the property itself, about each of its results. So [keeps]
   calls a copy of [turns] that also passes [k] along and has the property as its [ensures]. The
   proof of that rule can use it for the calls inside. If that isn't enough, the copy also promises what
   earlier properties say about the same call, as [sorted (upto low high)] needs to know that nothing in
   the list is less than [low]. *)
open Program

(* The one call of a function that [counts] its steps, for different variables of the property. *)
let call ~counts (p : func) =
  let known = List.map (fun param -> match param.shape with Bind { slot; _ } -> slot | _ -> -1) p.params in
  let calls e = match e.term with Call (name, args) when counts name -> [ name, args, e.ty ] | _ -> [] in
  let same (name, args, _) (other, more, _) = name = other && List.for_all2 (fun (a : expr) (b : expr) -> a.term = b.term) args more in
  match List.concat_map calls (expressions p) with
  | [] -> None
  | (name, args, output) as first :: rest ->
    let slots = List.map (fun (a : expr) -> match a.term with Var slot -> slot | _ -> -1) args in
    let own = List.for_all (fun slot -> slot >= 0 && List.mem slot known) slots && not (List.mem (-1) known) in
    if own && List.compare_lengths (List.sort_uniq compare slots) slots = 0 && List.for_all (same first) rest then Some (name, slots, (List.map (fun (a : expr) -> a.ty) args, output)) else None

(* [f] for the types of a call in [p]. *)
let typed (f : func) (p : func) (inputs, output) =
  Option.map (fun types -> { (Rename.func { Rename.nothing with ty = Instance.apply types } f) with arity = p.arity }) (Instance.arguments f inputs output)

(* The rule, the copy with this rule, and the property about the copy. The [earlier] rules only have
   the arguments of [f]. *)
let instead ~free ~earlier (f : func) slots (p : func) =
  let position slot = Option.get (List.find_index (fun param -> match param.shape with Bind b -> b.slot = slot | _ -> false) p.params) in
  let mine = List.map position slots in
  let others = List.filter (fun i -> not (List.mem i mine)) (List.mapi (fun i _ -> i) p.params) in
  let pick list = List.map (List.nth list) in
  let name = free (String.concat Text.inner_dot [ f.name; "for"; p.name ]) in
  let rule_name = free (String.concat Text.inner_dot [ f.name; "for"; p.name; "rule" ]) in
  let replace make body =
    let rec go (e : expr) = match e.term with Call (other, args) when other = f.name -> make e args | _ -> map_children go e in
    map_body go body in
  let result = unused_slot p in
  let binder slot ty span = { shape = Bind { slot; name = "result" }; pattern_type = ty; pattern_span = span } in
  let variable (param : pattern) = match param.shape with
    | Bind { slot; _ } -> { term = Var slot; ty = param.pattern_type; span = param.pattern_span }
    | _ -> invalid_arg "Borrowed.instead" in
  let rule =
    { p with name = rule_name; uid = rule_name; check = None; law = None; public = false; inside = Some p.name; reach = Private; sites = []; labels = None;
             optional = List.map (fun _ -> None) (p.inputs @ [ f.output ]);
             inputs = pick p.inputs others @ pick p.inputs mine @ [ f.output ];
             params = pick p.params others @ pick p.params mine @ [ binder result f.output p.span ];
             body = replace (fun e _ -> { e with term = Var result }) p.body } in
  let too body (r : func) =
    let args = List.map variable (pick p.params mine @ [ binder result f.output p.span ]) in
    let call = { term = Call (r.name, args); ty = bool; span = p.span } in
    { call with term = Primitive { name = "&&"; family = None; args = [ call; body ]; wraps = false } } in
  let rule = match rule.body with Expression body -> { rule with body = Expression (List.fold_left too body earlier) } | Function_cases _ -> rule in
  let first = unused_slot f in
  let extra = List.mapi (fun i at -> binder (first + i) (List.nth p.inputs at) f.span) others in
  let rec inside (e : expr) =
    match e.term with
    | Call (other, args) when other = f.name -> { e with term = Call (name, List.map variable extra @ List.map inside args) }
    | _ -> map_children inside e in
  let copy =
    { f with name; uid = name; public = false; inside = Some p.name; generic = Some (Option.value f.generic ~default:f.name); reach = Private; sites = [];
             labels = None; optional = List.map (fun _ -> None) others @ f.optional;
             inputs = pick p.inputs others @ f.inputs; params = extra @ f.params; body = map_body inside f.body;
             rules = [ Ensures, { predicate = rule_name; rule_file = None; rule_span = f.span; types = None; universal = false } ] } in
  let p = { p with body = replace (fun e args -> { e with term = Call (name, List.map variable (pick p.params others) @ args) }) p.body } in
  [ rule; copy; p ]

(* The program with such copies where a property has no proof without one. [counts] says which
   functions AnTT can't look inside, and [holds] whether some functions have a proof. *)
let add ~counts ~holds declarations =
  let step (before, after, rules) =
    match after with
    | [] -> assert false
    | (Function_def p as d) :: rest ->
      let all = functions (List.rev_append before after) in
      let free name = if List.exists (fun (g : func) -> g.name = name) all then name ^ "_too" else name in
      let attempt (name, slots, types) =
        Option.bind (typed (List.find (fun (g : func) -> g.name = name) all) p types) @@ fun f ->
        let known = List.filter_map (fun (g : func) -> if g.check <> None && g.name <> p.name then Some g.name else None) (functions before) in
        if not (Callbacks.plain { f with rules = List.remove_assoc Ensures f.rules }) || holds ~known (List.rev_append before after) [ p.name ] then None
        else
          (* The author's own rule about [f] can help like those of the copies. *)
          let own = List.filter_map (fun (kind, r) -> if kind = Ensures then Some (f.name, List.find (fun (g : func) -> g.name = r.predicate) all) else None) f.rules in
          let earlier = List.filter_map (fun (of_, (rule : func)) -> if of_ = f.name && rule.arity = 0 && f.arity = 0 then Some rule else None) (own @ rules) in
          let way earlier =
            let made = instead ~free ~earlier f slots p in
            let whole = List.rev_append before (List.map (fun g -> Function_def g) made @ rest) in
            if holds ~known whole (List.map (fun (g : func) -> g.name) made) then Some (f.name, made) else None in
          List.find_map way ([] :: if earlier = [] then [] else [ earlier ]) in
      let found = if p.check = None || p.recursive || p.rules <> [] then None else Option.bind (call ~counts p) attempt in
      (match found with
       | Some (of_, made) ->
         let rule = List.hd made in
         (* Only a rule without arguments of its own can help others. *)
         let f = List.find (fun (g : func) -> g.name = of_) all in
         let shared = List.length rule.inputs = List.length f.inputs + 1 in
         List.rev_append (List.map (fun g -> Function_def g) made) before, rest, (if shared then rules @ [ of_, rule ] else rules)
       | None -> d :: before, rest, rules)
    | d :: rest -> d :: before, rest, rules in
  let rec go (before, after, rules) = if after = [] then List.rev before else go (step (before, after, rules)) in
  let found = go ([], declarations, []) in
  if List.compare_lengths found declarations = 0 then None else Some found
