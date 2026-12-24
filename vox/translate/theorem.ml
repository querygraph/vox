(* Prove the claims of one function after another. *)
open Program
open Prove

type nonrec t = { search : t; mutable proved : (string * Goal.t) list }

let make ?libraries ?quiet ?authored ~file ~cases ~layouts target functions =
  { search = Prove.make ?libraries ?quiet ?authored ~file ~cases ~layouts target functions; proved = [] }

let goal ?measure t (d : Resolved.definition) =
  let goal = Goal.make ?sums:(if d.linear then Some t.copies else None) ?measure ~layouts:t.layouts t.target t.functions d in
  if d.func.recursive then Goal.with_limits goal else goal

let accept t s (body : Resolved.body) =
  match body with
  | Search { search; _ } -> Claims.tested t s search
  | _ -> Claims.returned t s

let subject t goal arguments (d : Resolved.definition) =
  let rec s = { goal; arguments; body = d.source; accept = (fun value path -> accept t s d.body value path) } in
  s

let body t s (d : Resolved.definition) path =
  let env = parameters d.func s.arguments in
  let loop () = Option.get s.goal.loop in
  match d.body with
  | Compute body -> eval t s body env path Result
  | Each { index; item; _ } -> Loops.each t s (loop ()) index item env path
  | Search { index; test; _ } -> Loops.each t s (loop ()) (Some index) test env path
  | Fold { seed; index; accumulator; step; _ } -> Loops.fold t s (loop ()) ~seed ~index ~accumulator ~step env path
  | Entry _ | Map _ -> invalid_arg "Theorem.body"

(* Look for a run of the fold that fails, on arrays with up to [longest] elements. *)
let example t (d : Resolved.definition) arguments =
  match d.body with
  | Fold { seed; index; accumulator; step; _ } ->
    let try_ length =
      let t = { t with cases = t.copies; names = 0; ranges = []; phase = None } in
      let goal = goal t d in
      match List.find_opt (fun (_, inputs, _) -> inputs = arguments) (Goal.cases goal), goal.loop with
      | Some (_, _, order), Some loop ->
        let s = subject t goal arguments d in
        let a = Path.length loop.array and b = Term.shift length Term.zero in
        let first = fresh t in
        let facts : Order.fact list =
          [ { left = a; right = b; proof = first }; { left = b; right = a; proof = fresh t } ] in
        let path = Path.start (Order.extend order facts) in
        let env = parameters d.func arguments in
        (match
           if Path.contradiction path = None then
             Loops.rehearse t s ~length ~seed ~index ~accumulator ~step env path
         with
         | () | exception Certificate.Large _ -> None
         | exception (Issue.Found { code = "V110"; _ } as found) -> Some found
         | exception Issue.Found _ -> None)
      | _ -> None in
    List.find_map try_ (List.init (Explain.longest_fold + 1) Fun.id)
  | _ -> None

let map t s (m : Data_map.t) ~holds =
  let goal = s.goal in
  Goal.certify goal (Option.get goal.loop) ^ " " ^ leaf t s (Data_map.proof m (List.hd goal.arguments) ~holds)

let entry t (goal : Goal.t) (worker : Resolved.definition) (call : Program.expr) =
  let name = worker.func.name in
  match List.assoc_opt name t.proved with
  | None ->
    Issue.raise_ ~file:t.search.file ~code:"V302" ~category:"proof" call.span
      "the entry calls %s. Supply its entry proof alongside the worker proof." name
  | Some prior ->
    List.iter (fun (limit, _) -> ignore (Goal.limit goal limit)) prior.limits;
    if goal.types <> prior.types then failwith "different evidence required at the validated call";
    let proof = Printf.sprintf "%s %s (%s)" (Entry.names worker.func).verify goal.plan (String.concat " " (prior.name :: goal.binders)) in
    Goal.theorem goal [ [], proof ]

(* What may get smaller in every call: an integer argument, its distance from the largest integer,
   the difference or the sum of two arguments, what is left of a sum, the depth of a list, or the
   sum of two depths, as when a call merges the rest of either list. One that some call passes on unchanged can't. *)
let measures layouts (d : Resolved.definition) =
  let f = d.func in
  let rec calls (e : Resolved.expr) =
    (match e.node with Again { args; _ } -> [ args ] | _ -> []) @ List.concat_map calls (Resolved.children e) in
  let calls = List.concat_map calls (Resolved.parts d.body) in
  let slots = List.map Resolved.slot f.params in
  let kept i args = match (List.nth args i : Resolved.expr).node with Var slot -> Some slot = List.nth slots i | _ -> false in
  let changes places = List.for_all (fun args -> not (List.for_all (fun i -> kept i args) places)) calls in
  let integers = List.concat (List.mapi (fun i ty -> if ty = int then [ i ] else []) f.inputs) in
  let argument i = Term.atom (Text.indexed "p" i) in
  let alone i =
    if changes [ i ] then [ Goal.difference (argument i) Path.low; Goal.difference Path.high (argument i) ] else [] in
  let both i j =
    let a = argument i and b = argument j in
    if i = j || not (changes [ i; j ]) then []
    else Goal.difference a b :: (if i < j then [ Goal.sum a b; Goal.left_of a b ] else []) in
  let depths = List.concat (List.mapi (fun i ty -> List.map (fun d -> i, d) (Option.to_list (Model.depth layouts ty (Text.indexed "p" i)))) f.inputs) in
  let deeper = List.filter_map (fun (i, depth) -> if changes [ i ] then Some (Goal.deeper [ depth ]) else None) depths in
  let together (i, a) = List.filter_map (fun (j, b) -> if i < j && changes [ i; j ] then Some (Goal.deeper [ a; b ]) else None) depths in
  deeper @ List.concat_map together depths @ List.concat_map alone integers @ List.concat_map (fun i -> List.concat_map (both i) integers) integers

(* A recursive function gets a theorem for every number of steps, by induction, and then one for
   the number that is always enough. *)
let by_steps t (d : Resolved.definition) clauses =
  let f = d.func in
  let cases = t.cases and names = t.names and ranges = t.ranges in
  let attempt measure =
    t.cases <- cases; t.names <- names; t.ranges <- ranges;
    let inner = goal ~measure t d in
    let proof = snd (Option.get inner.steps) in
    let natural x : Order.fact = { left = Term.zero; right = Term.atom (Text.app "pos₀" [ x ]); proof = Text.app "Recursion.natural" [ x ] } in
    let depths = List.filter_map Fun.id (List.mapi (fun i ty -> Model.depth t.layouts ty (Text.indexed "p" i)) f.inputs) in
    let stepped (left, pattern) prove =
      let order = Goal.enough measure left proof :: List.map natural depths in
      List.map (fun (patterns, proof) -> (Model.left, pattern) :: patterns, proof) (prove inner order) in
    t.step <- [ f.name, inner ];
    let none (goal : Goal.t) facts =
      match Order.contradiction (Order.extend (Goal.order goal) facts) with
      | Some proof -> [ [], proof ]
      | None -> failwith "a call without steps must be impossible" in
    let zero = stepped (Term.zero, "zero₀") none in
    let next = stepped (Term.shift 1 Goal.left, Text.app "suc₀" [ Model.left ]) clauses in
    let head = String.concat " " (Model.steps f.name :: []) in
    let induction = Goal.theorem ~unfolding:("\nunfolding " ^ head) inner (zero @ next) in
    let outer = goal t d in
    let known a b = match Goal.prove outer (Goal.order outer) a b with Some proof -> proof | None -> failwith "the limits are in order" in
    let plenty = Printf.sprintf "(Recursion.plenty %s %s)" Target.low Target.high in
    let number x = Term.atom (Text.app "pos₀" [ x ]) in
    let add (total, facts) depth =
      let sum = Printf.sprintf "(Recursion.both %s %s)" depth total in
      let fact : Order.fact =
        { left = Term.combine Plus (number depth) (number total); right = number sum; proof = Text.app "Recursion.add" [ depth; total ] } in
      sum, fact :: natural depth :: facts in
    let total, sums = List.fold_left add (plenty, []) depths in
    let widest = Goal.enough (Goal.difference Path.high Path.low) (number plenty) (Text.app "Recursion.enough" [ known Path.low Path.high ]) in
    let wanted = Goal.enough measure (number total) "" in
    let enough = match Order.prove (Order.extend (Goal.order outer) (widest :: sums)) wanted.left wanted.right with
      | Some proof -> proof
      | None -> failwith "every measure needs fewer steps" in
    let limits = List.map (fun (name, proof) -> proof, Goal.limit outer name) inner.limits in
    let facts = List.map2 (fun (a : Order.fact) (b : Order.fact) -> a.proof, b.proof) inner.facts outer.facts in
    let others = List.filter (fun name -> name <> Model.left && name <> proof && not (List.mem_assoc name (limits @ facts))) inner.binders in
    let same = List.combine others (List.filter (fun name -> not (List.exists (fun (_, x) -> x = name) (limits @ facts))) outer.binders) in
    let terms = ((Model.left, total) :: (proof, enough) :: limits) @ facts @ same in
    let applied = Text.app (Spelling.instance inner.name inner.parameters) (List.map (fun name -> List.assoc name terms) inner.binders) in
    outer, induction ^ "\n\n" ^ Goal.theorem outer [ [], applied ] in
  let rec first = function
    | [] ->
      Issue.raise_ ~file:t.file ~code:"V302" ~category:"proof" f.span
        "%s needs a proof that it ends. %s smaller or larger." (Explain.called f)
        (if Explain.is_loop f then "In every round, make an integer, or the difference or sum of two,"
         else "In every call to itself, pass on a part of a list or a tree, or make an integer argument, or the difference or sum of two,")
    | measure :: rest -> try attempt measure with Unbounded _ -> first rest in
  first (measures t.layouts d)

(* The clauses of a theorem, one for each case of the inputs. *)
let clauses t (d : Resolved.definition) ?structure goal facts =
  let f = d.func in
  let case (patterns, arguments, order) =
    let s = subject t goal arguments d in
    let path = Path.start order in
    let proof =
      match rule Requires f with
      | Some r when not r.universal ->
        let admitted ok path = choose t s ok path (body t s d) (fun _ -> leaf t s "tt") in
        enter t s ?types:r.types (List.assoc r.predicate t.functions) arguments path (Then admitted)
      | _ -> body t s d path in
    patterns, proof in
  let explained ((_, arguments, _) as inputs) =
    try case inputs with
    | Issue.Found { code = "V302"; _ } as unproved when t.phase <> None ->
      raise (Option.value (example t d arguments) ~default:unproved) in
  let started (patterns, arguments, order) = patterns, arguments, if facts = [] then order else Order.extend order facts in
  List.map (fun inputs -> explained (started inputs)) (Goal.cases ~layouts:t.layouts ?structure goal)

(* A property that isn't recursive itself. If it doesn't follow from the ones before it, try
   induction on each argument that a recursive function takes apart. *)
let property t (d : Resolved.definition) =
  let plain () = let goal = goal t d in goal, Goal.theorem goal (clauses t d goal []) in
  let by_induction (structure : Resolved.structure) () =
    let goal = Goal.with_limits (goal t { d with linear = true }) in
    t.induction <- Some (d, structure.places, goal);
    goal, Goal.theorem goal (clauses t d ~structure goal []) in
  match if Lemmas.usable d then Lemmas.structures d else [] with
  | [] -> plain ()
  | structures ->
    let deeper = Lemmas.deeper t.layouts d.func.inputs in
    let structures = structures @ List.map deeper structures in
    let quiet = t.quiet and cases = t.cases and names = t.names in
    let restore () = t.quiet <- quiet; t.cases <- cases; t.names <- names; t.induction <- None in
    let quietly way =
      t.quiet <- true;
      match way () with
      | found -> t.quiet <- quiet; t.induction <- None; Some found
      | exception (Unproved _ | Unbounded _ | Certificate.Large _ | Issue.Found { code = "V302" | "V402"; _ }) -> restore (); None in
    match List.find_map quietly (plain :: List.map by_induction structures) with
    | Some found -> found
    | None -> plain ()

(* The theorem about one function of a group, and its text. The theorems call each other for the
   parts of an argument, as the functions do. *)
let theorem prover (group : Resolved.definition list) (d : Resolved.definition) =
  let t = prover.search and f = d.func in
  t.phase <- None;
  t.step <- [];
  let found =
    match d.body with
    | Entry { worker; call; _ } -> let goal = goal t d in goal, entry prover goal worker call
    | Map { mapped; _ } ->
      let goal = goal t d in
      let holds = Option.map (fun _ -> Data_map.theorem mapped) f.check in
      goal, Goal.theorem goal [ [], map t (subject t goal goal.inputs d) mapped ~holds ]
    | _ ->
      try
        match d.structure with
        | Some structure ->
          t.step <- List.map (fun (d : Resolved.definition) -> d.func.name, goal t d) group;
          let goal = List.assoc f.name t.step in
          goal, Goal.theorem goal (clauses t d ~structure goal [])
        | None when f.recursive -> by_steps t d (clauses t d ?structure:None)
        | None when f.check <> None -> property t d
        | None -> let goal = goal t d in goal, Goal.theorem goal (clauses t d goal [])
      with Certificate.Large n ->
        Issue.resource ~file:t.file f.span "this arithmetic proof needs %s copies of a bound, raise --cases" (Z.to_string n) in
  t.step <- [];
  found

(* The functions that come later can use what was proved. *)
let finish t proved =
  let recursive = List.filter (fun (_, (goal : Goal.t)) -> goal.func.recursive) proved in
  t.recursive <- recursive @ t.recursive

let prove prover (group : Resolved.definition list) =
  let t = prover.search in
  let one (d : Resolved.definition) = let goal, text = theorem prover group d in (d.func.name, goal), text in
  let proved, texts = List.split (List.map one group) in
  finish t proved;
  let lemma (d : Resolved.definition) (_, (goal : Goal.t)) = if Lemmas.usable d && goal.required = [] then Some (d, goal) else None in
  t.lemmas <- t.lemmas @ List.filter_map Fun.id (List.map2 lemma group proved);
  prover.proved <- proved @ prover.proved;
  let range_only (_, (goal : Goal.t)) =
    goal.range_only && goal.loop = None && rule Requires goal.func = None && List.for_all (( = ) int) goal.func.inputs in
  t.ranges <- List.filter range_only proved @ t.ranges;
  Blocks.write texts

(* The author proved that a data function always returns true. Conclude it for the worker that
   applies it. The result is a definition for the code and one that joins it to the proof. *)
let lift prover (d : Resolved.definition) (m : Data_map.t) =
  let t = prover.search and name = d.func.name in
  let goal = Goal.make ~layouts:t.layouts t.target t.functions d in
  let arguments = String.concat " " (goal.parameters @ goal.binders) in
  let holds = "(" ^ String.concat " " ("ok₀" :: List.map Spelling.ty m.types) ^ ")" in
  let proof = leaf t (subject t goal goal.inputs d) (Data_map.proof m (List.hd goal.arguments) ~holds:(Some holds)) in
  Printf.sprintf "%s\n\npub lift₀%s : Goal_%s → Goal_%s\nlift₀%s ok₀ %s =\n  finish_%s %s %s"
    (Goal.manual goal).statement name m.func.name name name arguments name arguments proof,
  Printf.sprintf "lifted_%s : Code.Goal_%s\nlifted_%s = Code.lift₀%s proof_%s" name name name name m.func.name

(* The guesses that are wrong, and where the proofs of [mine] stop otherwise. Whatever calls the
   other functions can rely on their rules, and the properties that are [known] can help. *)
let gaps ?(known = []) prover ~mine definitions =
  let t = prover.search in
  let group ds =
    let gap (d : Resolved.definition) =
      if not (mine d.func) then None
      else match theorem prover ds d with
        | _ -> None
        | exception Unproved span -> Some span
        | exception Issue.Found { code = "V302" | "V402"; _ } -> Some d.func.span in
    let gaps = List.filter_map gap ds in
    let goals = List.map (fun (d : Resolved.definition) -> d.func.name, goal t d) ds in
    finish t goals;
    let lemma (d : Resolved.definition) (name, goal) = if List.mem name known && Lemmas.usable d then Some (d, goal) else None in
    t.lemmas <- t.lemmas @ List.filter_map Fun.id (List.map2 lemma ds goals);
    gaps in
  let stops = List.concat_map group (Resolved.groups definitions) in
  stops @ t.wrong
