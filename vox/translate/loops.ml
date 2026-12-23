(* Prove a loop from a proof about its body at an arbitrary position. *)
open Program
open Prove

(* One proof covers every position of a traversal or a search. *)
let each t s (loop : Goal.loop) index item env path =
  let valid = fresh t in
  let i = Path.position in
  let path = Path.extend path (Path.inside i loop.array valid) in
  let run path = eval t s item (bind index (Path.Int i) env) path Result in
  let proof =
    match loop.point, rule Requires s.goal.func with
    | Some _, Some r ->
      (* The condition tested this position too, so the body only has to be safe if it passed. *)
      let guard = List.assoc r.predicate t.functions in
      (match guard.body with
       | Search { index; test; _ } ->
         let env = bind (Some index) (Path.Int i) (parameters guard.func s.arguments) in
         let admit ok path = choose t s ok path run (fun _ -> leaf t s "tt") in
         eval t s test env path (Then admit)
       | _ -> invalid_arg "Loops.each")
    | _ -> run path in
  Printf.sprintf "%s (λ %s %s. %s)" (Goal.certify s.goal loop) Target.position valid proof

(* Any accumulator that fits. An option is followed once for each of its cases. *)
let state t ty ~name ~within path follow =
  let any value facts = Printf.sprintf "(λ %s %s. %s)" name within (follow value (Path.extend path facts)) in
  let integer = Path.Int (Term.atom name), Path.within Path.low (Term.atom name) Path.high within in
  match ty, Records.record t.records ty with
  | ty, _ when ty = char -> any (Path.Int (Term.atom name)) (Path.within Term.zero (Term.atom name) Path.byte within)
  | ty, _ when ty = int -> let value, facts = integer in any value facts
  | Data ("option", [ item ]), _ ->
    let value, facts = if item = int then integer else Path.scalar item name, [] in
    let none = Printf.sprintf "(λ %s. %s)" within (follow (Path.Optional None) path) in
    Printf.sprintf "(Choice.either %s %s)" none (any (Path.Optional (Some value)) facts)
  | _, Some record ->
    let value = Path.stored record name in
    any value (Path.bounded value within)
  | _ -> any (Path.scalar ty name) []

(* A fold keeps its invariant: at the start, and from each position to the next. So it holds
   at the end, where the result has to follow from it alone. *)
let fold t s (loop : Goal.loop) ~seed ~index ~accumulator ~step env path =
  let f = s.goal.func and at = s.body in
  let name = "acc₀" and within = "fit₀" and i = Path.position in
  let call r extra path follow =
    enter t s (List.assoc r.predicate t.functions) (s.arguments @ extra) path (Then follow) in
  let test count value path follow =
    match rule Invariant f with
    | None -> follow (Path.Bit true) path
    | Some r -> call r [ Path.Int count; value ] path follow in
  let shown reason ok path = truth t s ~at reason ok path (leaf t s) in
  let label = match rule Invariant f with None -> "a valid prefix" | Some r -> "the loop invariant " ^ r.predicate in
  let holds count (e : Resolved.expr) ?before value path =
    let safe = Claims.fitting t s ~at:e.source value path in
    let kept = pair safe (test count value path (shown label)) in
    match rule Step f, before with
    | Some r, Some before -> pair kept (call r [ Path.Int i; before; value ] path (shown ("step predicate " ^ r.predicate)))
    | _ -> kept in
  let assuming count x path follow =
    test count x path (fun ok path -> choose t s ok path follow (fun _ -> leaf t s "tt")) in
  t.phase <- Some Start;
  let start = eval t s seed env path (Then (fun value path -> holds Term.zero seed value path)) in
  (* Here only the bounds and the invariant are known, and no value of a particular run. *)
  let any path follow = state t f.output ~name ~within path follow in
  let live = Path.extend path (Path.inside i loop.array "live₀") in
  t.phase <- Some Induction;
  let next = Term.shift 1 i in
  let body = any live (fun x path ->
    let inner = bind (Some accumulator) x (bind (Some index) (Path.Int i) env) in
    assuming i x path (fun path -> eval t s step inner path (Then (holds next step ~before:x)))) in
  t.phase <- Some Return;
  let finish = any path (fun x path -> assuming (Path.length loop.array) x path (s.accept x)) in
  t.phase <- None;
  Printf.sprintf "%s (%s, (λ %s live₀. %s), %s)" (Goal.certify s.goal loop) start
    Target.position body finish

(* Follow a fold from its first value over an array with [length] elements. This never proves
   anything: a failure of the general proof may start from a value that no run reaches, and
   an example has to be reached. *)
let rehearse t s ~length ~seed ~index ~accumulator ~step env path =
  let f = s.goal.func in
  let outcomes e env path =
    let found = ref [] in
    ignore (eval t s e env path (Then (fun value path -> found := (value, path) :: !found; leaf t s "tt")));
    List.rev !found in
  let admitted kind extra path =
    match rule kind f with
    | None -> [ path ]
    | Some r ->
      let paths = ref [] in
      let accept path = paths := path :: !paths; leaf t s "tt" in
      let reject path =
        if kind = Requires then leaf t s "tt"
        else fail t s ~at:s.body path (Printf.sprintf "%s %s" (List.assoc kind rule_kinds) r.predicate) in
      let test ok path = choose t s ok path accept reject in
      ignore (enter t s (List.assoc r.predicate t.functions) (s.arguments @ extra) path (Then test));
      List.rev !paths in
  let rec visit j states =
    let position = Path.Int (Term.shift j Term.zero) in
    let continue (value, path) =
      let advance path =
        if j = length then begin ignore (s.accept value path); [] end
        else
          let inner = bind (Some accumulator) value (bind (Some index) position env) in
          let keep (after, path) = List.map (fun path -> after, path) (admitted Step [ position; value; after ] path) in
          List.concat_map keep (outcomes step inner path) in
      List.concat_map advance (admitted Invariant [ position; value ] path) in
    let following = List.concat_map continue states in
    if j < length then visit (j + 1) following in
  visit 0 (List.concat_map (outcomes seed env) (admitted Requires [] path))
