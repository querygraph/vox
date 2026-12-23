(* A pool, and labelled ~jobs and ~grain, only say how to run a parallel call. Its results don't
   depend on them. Take them out of the parameters, after checking that they go nowhere else. *)
open Program

(* An entry can pass them on: [if valid xs then Some (work pool xs) else None]. *)
let accepted f =
  match f.output, f.body with
  | Data ("option", [ t ]), Expression { term = If (_, { term = Make ({ tag = "Some"; family = "option" }, [ call ]); _ }, _); _ }
    when Fragment.array t ->
    (match call.term with
     | Call (callee, args) -> Some (call, (callee, args, [], []))
     | Schedule_call { callee; args; labels; settings } -> Some (call, (callee, args, labels, settings))
     | _ -> None)
  | _ -> None

let with_call f term =
  match f.body with
  | Expression ({ term = If (test, ({ term = Make (some, [ call ]); _ } as yes), no); _ } as e) ->
    let yes = { yes with term = Make (some, [ { call with term } ]) } in
    { f with body = Expression { e with term = If (test, yes, no) } }
  | _ -> f

let with_schedule f change =
  match f.body with
  | Expression ({ term = Traverse t; _ } as e) ->
    let operation = match t.operation with
      | Parallel s -> Parallel (change s)
      | Fill { initial; ranges = Some s } -> Fill { initial; ranges = Some (change s) }
      | other -> other in
    { f with body = Expression { e with term = Traverse { t with operation } } }
  | _ -> f

let place f = match f.body with Expression e -> e.span | Function_cases _ -> f.span
let rec drop n = function _ :: rest when n > 0 -> drop (n - 1) rest | items -> items
let without n f = { f with params = drop n f.params; inputs = drop n f.inputs; optional = drop n f.optional }

let mentions_pool f = Fragment.mentions (( = ) pool) f

(* The result says whether there was a pool. *)
let take_pool ~file f =
  let fail span =
    Issue.unsupported ~file span
      "pass a single first pool parameter directly as ~pool to Parallel.init or Scheduler.map, or as the first \
       argument of a guarded parallel call" in
  let call = match f.inputs with first :: _ when first = pool -> accepted f | _ -> None in
  let used = match call with
    | Some (_, (_, first :: _, _, _)) -> Some first
    | _ -> Option.bind (schedule f) (fun s -> s.pool) in
  match used with
  | None -> if mentions_pool f then fail f.span; f, false
  | Some used ->
    let slot = match f.params with
      | { shape = Bind { slot; _ }; pattern_type; _ } :: _
        when List.hd f.inputs = pool && not f.recursive && pattern_type = pool -> slot
      | { shape = Bind _; _ } :: _ when List.hd f.inputs = pool && not f.recursive -> fail used.span
      | _ -> fail f.span in
    if used.term <> Var slot || used.ty <> pool then fail used.span;
    let rest = without 1 f in
    let clean = match call with
      | Some (_, (callee, args, labels, _)) ->
        with_call rest (Schedule_call { callee; args = List.tl args; labels; settings = [ "pool", used ] })
      | None -> rest in
    let hidden = with_schedule clean (fun s -> { s with pool = None }) in
    if mentions_pool hidden then fail (place f);
    clean, true

let prepare_function ~file original =
  let f, pooled = take_pool ~file original in
  let fail span =
    Issue.unsupported ~file span
      "pass each labelled ~jobs or ~grain parameter directly to its own setting after any pool and before the data, \
       without capturing it" in
  let call = accepted f in
  let names, values =
    match call, schedule f with
    | Some (_, (_, args, labels, _)), _ ->
      let names = List.filter (fun name -> List.mem (Some name) labels) [ "jobs"; "grain" ] in
      names, List.filteri (fun i _ -> i < List.length names) args
    | None, Some s -> List.split (supplied s)
    | None, None -> [], [] in
  if f.labels = None && names = [] then f
  else begin
    let count = List.length names and start = if pooled then 1 else 0 in
    let label i = if i >= start && i < start + count then Some (List.nth names (i - start)) else None in
    let expected = List.init (List.length original.inputs) label in
    (match call with
     | Some (at, (_, args, labels, _)) ->
       if labels <> expected || List.compare_lengths args f.params <> 0 then fail at.span
     | None -> if schedule f = None then fail (place f));
    let rec integers n inputs =
      n = 0 || match inputs with t :: rest -> t = int && integers (n - 1) rest | [] -> false in
    if f.recursive || f.labels <> Some expected || count = 0 || List.length f.params <= count || not (integers count f.inputs)
    then fail f.span;
    let own slots (value : expr) p =
      match value.term, p.shape with
      | Var slot, Bind b when value.ty = int && p.pattern_type = int && b.slot = slot && not (List.mem slot slots) ->
        slot :: slots
      | _ -> fail value.span in
    let slots = List.fold_left2 own [] values (List.filteri (fun i _ -> i < count) f.params) in
    let clean = match call with
      | Some (_, (callee, args, labels, settings)) ->
        with_call f (Schedule_call { callee; args = drop count args; labels; settings = settings @ List.combine names values })
      | None -> f in
    let computed = match clean.body with
      | Expression { term = Traverse { length; body; operation; _ }; _ } ->
        length :: body :: (match operation with Fill { initial; _ } -> [ initial ] | _ -> [])
      | body -> roots body in
    let capture (e : expr) = match e.term with Var slot when List.mem slot slots -> fail e.span | _ -> () in
    List.iter capture (List.concat_map within computed);
    without count clean
  end

(* Only an entry may call a function with a loop, to return the array that it makes. *)
let entry loops f =
  let calls e = match e.term with Call (name, _) | Schedule_call { callee = name; _ } -> List.mem name loops | _ -> false in
  match f.output with
  | Data ("option", [ t ]) -> Fragment.limited t && traversal f = None && List.exists calls (expressions f)
  | _ -> false

let prepare ~file declarations =
  let loops = List.filter_map (fun f -> if traversal f = None then None else Some f.name) (functions declarations) in
  let prepare = function
    | Function_def f -> Function_def { (prepare_function ~file f) with entry = entry loops f }
    | d -> d in
  List.map prepare declarations
