(* Prove the claims of one function after another. *)
open Program
open Prove

type nonrec t = { search : t; mutable proved : (string * Goal.t) list }

let make ?libraries ?closing ?quiet ?authored ~file ~cases ~layouts target functions =
  { search = Prove.make ~help:Lemmas.truth ?libraries ?closing ?quiet ?authored ~file ~cases ~layouts target functions; proved = [] }

let goal ?measure ?counted t (d : Resolved.definition) =
  let goal = Goal.make ?sums:(if d.linear then Some t.copies else None) ?measure ?counted ~layouts:t.layouts t.target t.functions d in
  if d.func.recursive || counted <> None then Goal.with_limits goal else goal

(* The text of a theorem, once it is known which functions stay [folded]. Its proof can look inside those that it didn't
   keep closed itself. *)
let written ?(reads = []) t goal clauses =
  let closed = t.closed in
  fun folded ->
    let names = reads @ List.filter_map (fun name -> if List.mem name closed then None else Some (Model.run name)) folded in
    Goal.theorem ~unfolding:(if names = [] then "" else "\nunfolding " ^ String.concat " " names) goal clauses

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
    written t.search goal [ [], proof ]

(* What [prove] returns, and the functions whose definitions it reads. An attempt that fails reads none. *)
let reading t prove =
  let before = t.opened in
  t.opened <- [];
  match prove () with
  | found ->
    let mine = t.opened in
    t.opened <- mine @ List.filter (fun d -> not (List.memq d mine)) before;
    found, mine
  | exception e -> t.opened <- before; raise e

(* A recursive function gets a theorem for every number of steps, by induction, and then one for
   the number that is always enough. *)
let by_steps ?property t (d : Resolved.definition) clauses =
  let f = d.func in
  let cases = t.cases and names = t.names and ranges = t.ranges in
  let attempt by =
    let measure = Ending.measure t.layouts f.inputs by in
    t.cases <- cases; t.names <- names; t.ranges <- ranges;
    let counted = property = None in
    let inner = goal ~measure ~counted t d in
    let proof = snd (Option.get inner.steps) in
    let depths = List.filter_map Fun.id (List.mapi (fun i ty -> Model.depth t.layouts ty (Text.indexed "p" i)) f.inputs) in
    let stepped (left, pattern) prove =
      let order = Goal.enough measure left proof :: List.map Ending.natural depths in
      List.map (fun (patterns, proof) -> (Model.left, pattern) :: patterns, proof) (prove inner order) in
    if counted then t.step <- [ f.name, inner ] else t.induction <- Some (d, Smaller, inner);
    let none (goal : Goal.t) facts =
      match Order.contradiction (Order.extend (Goal.order goal) facts) with
      | Some proof -> [ [], proof ]
      | None -> failwith "a call without steps must be impossible" in
    let zero = stepped (Term.zero, "zero₀") none in
    let next, opened = reading t (fun () -> stepped (Term.shift 1 Goal.left, Text.app "suc₀" [ Model.left ]) clauses) in
    let read = List.map (fun (d : Resolved.definition) -> d.func.name) (if counted then [ d ] else opened) in
    let induction = written ~reads:(List.map Model.steps read) t inner (zero @ next) in
    let outer = goal ~counted t d in
    let inputs = List.mapi (fun i ty -> ty, Text.indexed "p" i) f.inputs in
    let total = Model.total t.layouts inputs and order = Goal.order outer in
    let wanted = Goal.enough measure (Ending.number total) "" in
    let enough = match Order.prove (Order.extend order (Ending.plenty t.layouts outer order inputs)) wanted.left wanted.right with
      | Some proof -> proof
      | None -> failwith "every measure needs fewer steps" in
    let limits = List.map (fun (name, proof) -> proof, Goal.limit outer name) inner.limits in
    let facts = List.map2 (fun (a : Order.fact) (b : Order.fact) -> a.proof, b.proof) inner.facts outer.facts in
    let others = List.filter (fun name -> name <> Model.left && name <> proof && not (List.mem_assoc name (limits @ facts))) inner.binders in
    let same = List.combine others (List.filter (fun name -> not (List.exists (fun (_, x) -> x = name) (limits @ facts))) outer.binders) in
    let terms = ((Model.left, total) :: (proof, enough) :: limits) @ facts @ same in
    let applied = Text.app (Spelling.instance inner.name inner.parameters) (List.map (fun name -> List.assoc name terms) inner.binders) in
    if counted then t.counted <- (f.name, (by, inner)) :: t.counted;
    let whole = written t outer [ [], applied ] in
    outer, (fun folded -> induction folded ^ "\n\n" ^ whole folded) in
  let rec first = function
    | [] ->
      if not t.quiet then Explain.endless ~file:t.file ~libraries:t.libraries ~layouts:t.layouts ~authored:t.authored t.target t.functions f;
      Issue.raise_ ~file:t.file ~code:"V302" ~category:"proof" f.span
        "%s needs a proof that it ends. %s smaller or larger." (Explain.called f)
        (if Explain.is_loop f then "In every round, make an integer, or the difference or sum of two,"
         else "In every call to itself, pass on a part of a list or a tree, or make an integer argument, or the difference or sum of two,")
    | by :: rest -> try attempt by with Unbounded _ -> first rest in
  match property with Some by -> attempt by | None -> first (Ending.candidates t.layouts d)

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

(* The functions of the author that don't call themselves and that an earlier property is about. *)
let closed (t : Prove.t) =
  let helper (f : func) =
    top f && not (f.recursive || Equality.own f) && f.check = None && List.mem_assoc f.name t.proved in
  let rec helpers (e : Resolved.expr) =
    (match e.node with
     | Call { callee = { body = Compute _; given = []; func; _ }; library = None; _ } when helper func -> [ func.name ]
     | _ -> [])
    @ List.concat_map helpers (Resolved.children e) in
  let about ((d : Resolved.definition), _) = if Lemmas.is_law d then [] else List.concat_map helpers (Resolved.parts d.body) in
  if t.closing then List.sort_uniq compare (List.concat_map about t.lemmas) else []

(* A property that isn't recursive itself. If it doesn't follow from the ones before it, try
   induction on each argument that a recursive function takes apart. *)
let property t (d : Resolved.definition) =
  let plain () = let goal = goal t d in goal, written t goal (clauses t d goal []) in
  let by_induction (structure : Resolved.structure) () =
    let goal = Goal.with_limits (goal t { d with linear = true }) in
    t.induction <- Some (d, Parts structure.places, goal);
    goal, written t goal (clauses t d ~structure goal []) in
  let by_size opens property () =
    t.opens <- opens;
    let d = { d with linear = true } in
    by_steps ~property t d (clauses t d ?structure:None) in
  let closed = if Lemmas.usable d then closed t else [] in
  match if Lemmas.usable d then Lemmas.structures d, Lemmas.sized t d else [], [] with
  | [], [] when closed = [] -> plain ()
  | structures, sized ->
    let deeper = Lemmas.deeper t.layouts d.func.inputs in
    let structures = structures @ List.map deeper structures in
    let quiet = t.quiet and cases = t.cases and names = t.names and folded = t.folded in
    let restore () = t.quiet <- quiet; t.cases <- cases; t.names <- names; t.folded <- folded; t.induction <- None; t.opens <- Nothing; t.closed <- [] in
    let quietly way =
      t.quiet <- true;
      match way () with
      | found -> t.quiet <- quiet; t.induction <- None; t.opens <- Nothing; t.closed <- []; Some found
      | exception (Unproved _ | Unbounded _ | Certificate.Large _ | Issue.Found { code = "V302" | "V402"; _ }) -> restore (); None in
    let ways = plain :: List.map by_induction structures @ List.map (by_size Instead) sized @ List.map (by_size Both) sized in
    (* What is proved about a function can be all that is needed, and has fewer cases than its definition. *)
    let apart way () = t.closed <- closed; way () in
    match List.find_map quietly ((if closed = [] then [] else List.map apart ways) @ ways) with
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
      goal, written t goal [ [], map t (subject t goal goal.inputs d) mapped ~holds ]
    | _ ->
      try
        match d.structure with
        | Some structure ->
          t.step <- List.map (fun (d : Resolved.definition) -> d.func.name, goal t d) group;
          let goal = List.assoc f.name t.step in
          goal, written t goal (clauses t d ~structure goal [])
        | None when f.recursive -> by_steps t d (clauses t d ?structure:None)
        | None when f.check <> None -> property t d
        | None -> let goal = goal t d in goal, written t goal (clauses t d goal [])
      with Certificate.Large n ->
        Issue.resource ~file:t.file f.span "this arithmetic proof needs %s copies of a bound, raise --cases" (Z.to_string n) in
  t.step <- [];
  found

(* The functions that come later can use what was proved. *)
let finish (t : Prove.t) proved =
  let known (_, (goal : Goal.t)) = goal.func.check = None && goal.loop = None in
  t.proved <- List.filter known proved @ t.proved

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
  fun folded -> Blocks.write (List.map (fun text -> text folded) texts)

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

(* What a search in a program keeps for the next one: why a function that counts its steps ends, if
   that has a proof, and how many cases the proof of a function took. *)
type memory = { endings : (string, (Ending.t * Goal.t) option) Hashtbl.t; costs : (string, int) Hashtbl.t }

let memory () = { endings = Hashtbl.create 8; costs = Hashtbl.create 8 }

(* Where the proofs of [mine] stop, by the names of the functions, and the guesses that are wrong. Whatever calls the
   other functions can rely on their rules, and the properties that are [known] can help. A proof
   that reads the definition of another function needs the reason why that one ends. What the
   [memory] has a proof of only uses up its cases again. With [first], don't look any further than
   the first place. A [patient] search goes on after each place, and says those with the wrong guesses. *)
let gaps ?(known = []) ?memory ?(first = false) ?(patient = false) prover ~mine definitions =
  let t = prover.search and over = ref false in
  t.patient <- patient;
  let ending { endings; _ } ds (d : Resolved.definition) =
    let name = d.func.name in
    let find () =
      match theorem prover ds d with
      | _ -> List.assoc_opt name t.counted
      | exception (Unproved _ | Issue.Found { code = "V302" | "V402"; _ }) -> None in
    let found = match Hashtbl.find_opt endings name with
      | Some found -> found
      | None -> let found = find () in Hashtbl.replace endings name found; found in
    if not (List.mem_assoc name t.counted) then Option.iter (fun reason -> t.counted <- (name, reason) :: t.counted) found in
  let group ds =
    let gap (d : Resolved.definition) =
      let name = d.func.name and before = t.cases in
      let ends () = if Grown.possible d then Option.iter (fun memory -> ending memory ds d) memory in
      match Option.bind memory (fun { costs; _ } -> Hashtbl.find_opt costs name) with
      | _ when !over -> None
      | _ when not (mine d.func) -> ends (); None
      | Some cost when cost < before -> ends (); t.cases <- before - cost; None
      | _ ->
        match theorem prover ds d with
        | _ ->
          let keep { endings; costs } =
            Hashtbl.replace costs name (before - t.cases);
            if Grown.possible d then Hashtbl.replace endings name (List.assoc_opt name t.counted) in
          Option.iter keep memory;
          None
        | exception Unproved span -> Some (d.func.name, span)
        | exception Issue.Found { code = "V302" | "V402"; _ } -> Some (d.func.name, d.func.span) in
    let gap d = let found = gap d in if first && found <> None then over := true; found in
    let gaps = List.filter_map gap ds in
    let goals = List.map (fun (d : Resolved.definition) -> d.func.name, goal t d) ds in
    finish t goals;
    let lemma (d : Resolved.definition) (name, goal) = if List.mem name known && Lemmas.usable d then Some (d, goal) else None in
    t.lemmas <- t.lemmas @ List.filter_map Fun.id (List.map2 lemma ds goals);
    gaps in
  let stops = List.concat_map group (Resolved.groups definitions) in
  stops, t.wrong
