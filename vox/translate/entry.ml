(* A function that validates its input: [if valid xs then Some (work xs) else None]. The worker
   relies on what the validator tests, so both calls have to pass the same arguments. *)
open Program

(* The names of the theorem in the library, for a worker that runs in parallel or not. *)
type names = { plan : string; theorem : string; verify : string }

let names (worker : func) =
  match traversal worker with
  | Some { operation = Parallel s; _ } when supplied s <> [] ->
    { plan = "Parallel.Scheduled"; theorem = "Parallel.Configured"; verify = "Parallel.configure" }
  | Some { operation = Parallel _; _ } ->
    { plan = "Parallel.Admission"; theorem = "Parallel.Admitted"; verify = "Parallel.admit" }
  | _ -> { plan = "Entry.Plan"; theorem = "Entry.Verified"; verify = "Entry.verify" }

let read ~file functions (f : func) (body : expr) : Resolved.body =
  let fail span message = Issue.unsupported ~file span "%s" message in
  if f.check <> None || f.rules <> [] then
    fail f.span "the entry already covers both branches and takes no precondition";
  let slots = List.filter_map Resolved.slot f.params in
  if f.arity > 0 || List.compare_lengths slots f.params <> 0 then
    fail f.span "give the entry concrete types and a name for each parameter";
  let expect ~at condition message = if not condition then fail at message in
  let element = match f.output with Data (_, [ t ]) -> t | t -> t in
  let test, yes, no =
    match body.term with
    | If (test, yes, no) when body.ty = f.output -> test, yes, no
    | _ -> fail body.span "expected if valid xs then Some (work xs) else None" in
  let payload (e : expr) tag =
    match e.term with
    | Make ({ family = "option"; tag = found }, args) when found = tag && e.ty = f.output -> args
    | _ -> expect ~at:e.span false (Printf.sprintf "expected %s on this branch of the validated call" tag); [] in
  ignore (payload no "None");
  let call = List.hd (payload yes "Some") in
  let callee (e : expr) result : Resolved.definition =
    let name, args = match e.term with
      | Call (name, args) | Schedule_call { callee = name; args; _ } -> name, args
      | _ -> "", [] in
    expect ~at:e.span (List.mem_assoc name functions) "call a function defined earlier in this module";
    let callee : Resolved.definition = List.assoc name functions in
    let g = callee.func in
    expect ~at:e.span
      (g.inputs = f.inputs && g.output = result && e.ty = result && List.compare_lengths args f.params = 0 && g.arity = 0)
      "use the same data arguments and types at each call";
    let same (arg : expr) (slot, ty) =
      expect ~at:arg.span (arg.term = Var slot && arg.ty = ty)
        "pass the same unmodified arguments in order to the validator and worker" in
    List.iter2 same args (List.combine slots (List.map (fun p -> p.pattern_type) f.params));
    callee in
  let validator = callee test bool in
  let worker = callee call element in
  (match rule Requires worker.func with
   | Some { universal = true; predicate; _ } when predicate = validator.func.name -> ()
   | _ -> fail test.span "use the worker's declared Iarray.for_all precondition here");
  let given = match call.term with Schedule_call { settings; _ } -> List.map fst settings | _ -> [] in
  let pooled names = List.mem "pool" names and settings = List.filter (( <> ) "pool") in
  let own = match schedule worker.func with
    | None -> []
    | Some s -> (if s.pool = None then [] else [ "pool" ]) @ List.map fst (supplied s) in
  expect ~at:call.span (pooled given = pooled own) "pass the original pool to the worker on acceptance";
  expect ~at:call.span (settings given = settings own) "forward each scheduling argument to its own parameter";
  (match traversal worker.func with
   | Some { operation = Tabulate | Fill _ | Parallel _; _ } ->
     let filled = match traversal worker.func with Some { operation = Fill _; _ } -> true | _ -> false in
     expect ~at:call.span (match worker.body with Map _ -> false | _ -> not filled && rule Same_as worker.func = None)
       "use a guarded traversal with its own result predicate";
     expect ~at:call.span
       (not (Resolved.fails worker.body) || rule Ensures_each worker.func <> None || worker.func.check <> None)
       "the public call needs a worker that returns a value at every index"
   | _ -> fail call.span "use a guarded traversal or parallel initializer");
  Entry { validator; worker; call }
