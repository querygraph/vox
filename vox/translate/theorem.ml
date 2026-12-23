(* Prove the claims of one function after another. *)
open Program
open Prove

type nonrec t = { search : t; mutable proved : (string * Goal.t) list }

let make ~file ~cases ~records target functions =
  { search = Prove.make ~file ~cases ~records target functions; proved = [] }

let goal t (d : Resolved.definition) =
  Goal.make ?sums:(if d.linear then Some t.copies else None) ~records:t.records t.target t.functions d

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
  | Entry _ -> invalid_arg "Theorem.body"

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

let entry t (goal : Goal.t) (worker : Resolved.definition) (call : Program.expr) =
  let name = worker.func.name in
  match List.assoc_opt name t.proved with
  | None ->
    Issue.raise_ ~file:t.search.file ~code:"V302" ~category:"proof" call.span
      "the entry calls %s. Supply its entry proof alongside the worker proof." name
  | Some prior ->
    List.iter (fun (limit, _) -> ignore (Goal.limit goal limit)) prior.limits;
    if goal.types <> prior.types then failwith "different evidence required at the validated call";
    let proof = Printf.sprintf "Entry.verify %s (%s)" goal.plan (String.concat " " (prior.name :: goal.binders)) in
    Goal.theorem goal [ [], proof ]

let prove prover (d : Resolved.definition) =
  let t = prover.search and f = d.func in
  let goal = goal t d in
  match d.body with
  | Entry { worker; call; _ } -> entry prover goal worker call
  | _ ->
    t.phase <- None;
    let case (patterns, arguments, order) =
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
    match List.map (explained case) (Goal.cases goal) with
    | exception Certificate.Large n ->
      Issue.resource ~file:t.file f.span "this arithmetic proof needs %s copies of a bound, raise --cases" (Z.to_string n)
    | clauses ->
      prover.proved <- (f.name, goal) :: prover.proved;
      if goal.range_only && goal.loop = None && rule Requires f = None && List.for_all (( = ) int) f.inputs then
        t.ranges <- (f.name, goal) :: t.ranges;
      Goal.theorem goal clauses
