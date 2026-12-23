(* Prove the claims of one function after another. *)
open Program
open Prove

type nonrec t = { search : t; mutable proved : (string * Goal.t) list }

let make ?libraries ~file ~cases ~layouts target functions =
  { search = Prove.make ?libraries ~file ~cases ~layouts target functions; proved = [] }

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
   or the difference or the sum of two arguments. One that some call passes on unchanged can't. *)
let measures (d : Resolved.definition) =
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
    else Goal.difference a b :: (if i < j then [ Goal.sum a b ] else []) in
  List.concat_map alone integers @ List.concat_map (fun i -> List.concat_map (both i) integers) integers

(* A recursive function gets a theorem for every number of steps, by induction, and then one for
   the number that is always enough. *)
let by_steps t (d : Resolved.definition) clauses =
  let f = d.func in
  let cases = t.cases and names = t.names and ranges = t.ranges in
  let attempt measure =
    t.cases <- cases; t.names <- names; t.ranges <- ranges;
    let inner = goal ~measure t d in
    let proof = snd (Option.get inner.steps) in
    let stepped (left, pattern) prove =
      let order = [ Goal.enough measure left proof ] in
      List.map (fun (patterns, proof) -> (Model.left, pattern) :: patterns, proof) (prove inner order) in
    t.step <- Some inner;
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
    let count = Term.atom (Text.app "pos₀" [ plenty ]) in
    let widest = Goal.enough (Goal.difference Path.high Path.low) count (Text.app "Recursion.enough" [ known Path.low Path.high ]) in
    let wanted = Goal.enough measure count "" in
    let enough = match Order.prove (Order.extend (Goal.order outer) [ widest ]) wanted.left wanted.right with
      | Some proof -> proof
      | None -> failwith "every measure needs fewer steps" in
    let limits = List.map (fun (name, proof) -> proof, Goal.limit outer name) inner.limits in
    let facts = List.map2 (fun (a : Order.fact) (b : Order.fact) -> a.proof, b.proof) inner.facts outer.facts in
    let others = List.filter (fun name -> name <> Model.left && name <> proof && not (List.mem_assoc name (limits @ facts))) inner.binders in
    let same = List.combine others (List.filter (fun name -> not (List.exists (fun (_, x) -> x = name) (limits @ facts))) outer.binders) in
    let terms = ((Model.left, plenty) :: (proof, enough) :: limits) @ facts @ same in
    let applied = Text.app (Spelling.instance inner.name inner.parameters) (List.map (fun name -> List.assoc name terms) inner.binders) in
    t.step <- None;
    t.recursive <- (f.name, outer) :: t.recursive;
    outer, induction ^ "\n\n" ^ Goal.theorem outer [ [], applied ] in
  let rec first = function
    | [] ->
      Issue.raise_ ~file:t.file ~code:"V302" ~category:"proof" f.span
        "%s needs a proof that it ends. In every call to itself, make one integer argument, or the difference or sum of two, \
         smaller, or make one larger." f.name
    | measure :: rest -> try attempt measure with Unbounded _ -> first rest in
  first (measures d)

let prove prover (d : Resolved.definition) =
  let t = prover.search and f = d.func in
  let goal = goal t d in
  match d.body with
  | Entry { worker; call; _ } -> entry prover goal worker call
  | Map { mapped; _ } ->
    let holds = Option.map (fun _ -> Data_map.theorem mapped) f.check in
    Goal.theorem goal [ [], map t (subject t goal goal.inputs d) mapped ~holds ]
  | _ ->
    t.phase <- None;
    let case goal (patterns, arguments, order) =
      let s = subject t goal arguments d in
      let path = Path.start order in
      let proof =
        match rule Requires f with
        | Some r when not r.universal ->
          let admitted ok path = choose t s ok path (body t s d) (fun _ -> leaf t s "tt") in
          enter t s (List.assoc r.predicate t.functions) arguments path (Then admitted)
        | _ -> body t s d path in
      patterns, proof in
    let explained case ((_, arguments, _) as inputs) =
      try case inputs with
      | Issue.Found { code = "V302"; _ } as unproved when t.phase <> None ->
        raise (Option.value (example t d arguments) ~default:unproved) in
    let clauses goal facts =
      let started (patterns, arguments, order) = patterns, arguments, if facts = [] then order else Order.extend order facts in
      List.map (fun inputs -> explained (case goal) (started inputs)) (Goal.cases goal) in
    match if f.recursive then by_steps t d clauses else (let clauses = clauses goal [] in goal, Goal.theorem goal clauses) with
    | exception Certificate.Large n ->
      Issue.resource ~file:t.file f.span "this arithmetic proof needs %s copies of a bound, raise --cases" (Z.to_string n)
    | goal, theorem ->
      prover.proved <- (f.name, goal) :: prover.proved;
      if goal.range_only && goal.loop = None && rule Requires f = None && List.for_all (( = ) int) f.inputs then
        t.ranges <- (f.name, goal) :: t.ranges;
      theorem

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
