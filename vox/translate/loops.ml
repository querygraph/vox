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

(* A fold keeps its invariant: at the start, and from each position to the next. So it holds
   at the end, where the result has to follow from it alone. *)
let fold t s (loop : Goal.loop) ~seed ~index ~accumulator ~step env path =
  let f = s.goal.func and at = s.body in
  let x = Term.atom "acc₀" and i = Path.position in
  let call r extra path follow =
    let extra = List.map (fun x -> Path.Int x) extra in
    enter t s (List.assoc r.predicate t.functions) (s.arguments @ extra) path (Then follow) in
  let test count value path follow =
    match rule Invariant f with
    | None -> follow (Path.Bit true) path
    | Some r -> call r [ count; value ] path follow in
  let shown reason ok path = truth t s ~at reason ok path (leaf t s) in
  let label = match rule Invariant f with None -> "a valid prefix" | Some r -> "the loop invariant " ^ r.predicate in
  let holds count (e : Resolved.expr) ~change value path =
    let value = integer value in
    let safe = fits t s ~at:e.source path value in
    let kept = pair safe (test count value path (shown label)) in
    match rule Step f with
    | Some r when change -> pair kept (call r [ i; x; value ] path (shown ("step predicate " ^ r.predicate)))
    | _ -> kept in
  let assuming count path follow =
    test count x path (fun ok path -> choose t s ok path follow (fun _ -> leaf t s "tt")) in
  t.phase <- Some Start;
  let start = eval t s seed env path (Then (holds Term.zero seed ~change:false)) in
  (* Here only the bounds and the invariant are known, and no value of a particular run. *)
  let within = Path.extend path (Path.within Path.low x Path.high "fit₀") in
  let live = Path.extend within (Path.inside i loop.array "live₀") in
  let inner = bind (Some accumulator) (Path.Int x) (bind (Some index) (Path.Int i) env) in
  t.phase <- Some Induction;
  let next = Term.shift 1 i in
  let body = assuming i live (fun path -> eval t s step inner path (Then (holds next step ~change:true))) in
  t.phase <- Some Return;
  let finish = assuming (Path.length loop.array) within (s.accept (Path.Int x)) in
  t.phase <- None;
  Printf.sprintf "%s (%s, (λ %s live₀ %s fit₀. %s), (λ %s fit₀. %s))" (Goal.certify s.goal loop) start
    Target.position (Term.show x) body (Term.show x) finish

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
