(* Resolve the functions of a module that computes with machine integers. *)
open Program

type t = {
  file : string;
  target : Target.t;
  layouts : Layouts.t;
  libraries : Resolved.library list;  (* Those that this module uses itself. *)
  offers : bool;  (* Other modules rely on the rules of this one. *)
  maps : (string * Data_map.t) list;  (* The workers that only apply a data function. *)
  mutable functions : (string * Resolved.definition) list;  (* The latest first. *)
  mutable literals : Z.t list;
  mutable next : int;  (* A slot that the function doesn't use yet. *)
  mutable labels : int;  (* How many shared cases surround this expression. *)
  mutable current : func list;  (* The functions that are being read, if they can call themselves. *)
  mutable unwraps : bool;  (* Some function uses [Option.get]. *)
}

type scope = (int * (ty * int)) list  (* The slot in the source, its type and the slot in the model. *)

let make ?(libraries = []) ?(offers = false) ~file ~layouts ~maps target =
  { libraries; offers; file; target; layouts; maps; functions = []; literals = []; next = 0; labels = 0; current = []; unwraps = false }
let fail t span format = Issue.unsupported ~file:t.file span format
let unused t = let slot = t.next in t.next <- slot + 1; slot
let is_true value (e : expr) = e.term = Make ({ family = "bool"; tag = string_of_bool value }, [])

(* A pattern that takes any value under one name. *)
let simple p = match p.shape with Bind _ | Any -> true | _ -> false
let plainly pattern body = { pattern; guard = None; admitted = None; body }

let bind t ?(any_element = false) ?(parameter = false) (scope : scope) p : scope =
  let element = Fragment.element p.pattern_type in
  match p.shape with
  | Bind _ | Any when not (Layouts.supported t.layouts element || (parameter && Layouts.parameter_type t.layouts element) || (any_element && Fragment.array p.pattern_type)) ->
    fail t p.pattern_span "expected a checked value or an immutable array of checked values"
  | Any -> scope
  | Bind { slot; _ } ->
    if List.mem_assoc slot scope then fail t p.pattern_span "duplicate local slot";
    (slot, (p.pattern_type, slot)) :: scope
  | _ -> fail t p.pattern_span "expected a variable or wildcard"

(* Read in evaluation order, so that the first problem is the one to report. *)
let rec read t scope (e : expr) : Resolved.expr =
  let fail message = fail t e.span "%s" message in
  let node node : Resolved.expr = { node; source = e } in
  let sub = read t scope in
  let pair a b = let a = sub a in let b = sub b in a, b in
  match e.term with
  | Var slot ->
    (match List.assoc_opt slot scope with
     | Some (ty, model) when ty = e.ty -> node (Var model)
     | _ -> fail "unbound or polymorphic local variable")
  | Assert { test; body; _ } ->
    if test.ty <> bool then Issue.unsupported ~file:t.file test.span "expected a Boolean assertion";
    let test, body = pair test body in
    node (Assert (test, body))
  | Empty_option ->
    t.unwraps <- true;
    node (Unreachable "a present value in Option.get")
  | Unreachable { test; _ } ->
    if not (is_true false test) then
      Issue.unsupported ~file:t.file test.span "use assert condition followed by a semicolon and the result";
    node (Unreachable "an unreachable branch")
  | Let (p, value, body) when not (simple p) -> sub { e with term = Match (value, [ plainly p body ]) }
  | Let (p, value, body) ->
    let value = sub value in
    (match Resolved.slot p, value.node with
     (* Another name for a variable changes nothing. *)
     | Some slot, Var _ -> naming scope [ slot, value ] (fun scope -> read t scope body)
     | _ ->
       let body = read t (bind t scope p) body in
       node (Bind (Resolved.slot p, value, body)))
  | Match (subject, cases) -> choice t scope ~follow:(read t) e subject cases
  | Integer n ->
    if Z.lt n t.target.minimum || Z.gt n t.target.maximum then fail "integer literal outside the captured target";
    if Z.gt (Z.abs n) Z.one then t.literals <- n :: t.literals;
    node (Integer n)
  | Text s ->
    t.literals <- List.map Z.of_int (String.length s :: Characters.codes s) @ t.literals;
    node (Text s)
  | Smallest -> node (Limit Down)
  | Largest -> node (Limit Up)
  | Make ({ family = "bool"; tag }, _) -> node (Boolean (tag = "true"))
  | Make ({ tag; _ }, args) when Layouts.supported t.layouts e.ty -> node (Make (tag, List.map sub args))
  | Pair parts when Layouts.supported t.layouts e.ty -> node (Make ("", List.map sub parts))
  | If (test, yes, no) ->
    let test = sub test in
    let yes, no = pair yes no in
    node (Choose (test, yes, no))
  | Primitive { name; family; args; wraps } ->
    let args = List.map sub args in
    (match primitive t e ~name ~family ~wraps args with
     | Some found -> node found
     | None -> fail "expected a signed comparison or Boolean connective")
  | Call (name, args) -> call t e name (List.map sub args)
  | Traverse { operation = Search _; _ } -> fail "return the Iarray search directly, without nesting"
  | Traverse { operation = Fold _; _ } -> fail "return Iarray.fold_left directly, without nesting"
  | Traverse { operation = Fill { ranges = Some _; _ }; _ } -> fail "return the immutable array directly, without nesting"
  (* [Loops_apart] moves the others. *)
  | Traverse { operation = Tabulate | Fill _; _ } -> fail "move this loop to a function of its own, because it uses a function that is passed in"
  | Traverse { operation = Parallel _; _ } -> fail "return Parallel.init directly, without nesting or cancellation"
  | Raise { name; _ } -> node (Unreachable ("never raising " ^ name))
  | Record { base; fields; record; _ } ->
    let types = match e.ty, Layouts.fields t.layouts e.ty with
      | Data (name, _), Some types when name = record.family -> types
      | _ -> fail "expected a record of values that Vox can check" in
    let update (b : expr) =
      if b.ty <> e.ty then fail "a checked update cannot change the record type";
      sub b in
    let base = Option.map update base in
    let field ty (value : expr) =
      if value.ty <> ty then Issue.unsupported ~file:t.file value.span "field expression has the wrong type";
      sub value in
    node (Record { tag = record.tag; base; fields = List.map2 (fun ty value -> Option.map (field ty) value) types fields })
  | Field { base; index; record; _ } ->
    (match base.ty, Layouts.fields t.layouts base.ty with
     | Data (name, _), Some types when name = record.family && List.nth_opt types index = Some e.ty ->
       node (Field { index; base = sub base })
     | _ -> fail "expected a field of a record of values that Vox can check")
  | Schedule_call _ -> fail "use labelled arguments only in a validated parallel call"
  | Import { unit_name; name; args; _ } ->
    let args = List.map sub args in
    (match List.find_opt (fun (l : Resolved.library) -> l.library = unit_name) t.libraries with
     | Some library when List.mem_assoc name library.definitions ->
       if not (List.assoc name library.definitions).func.public then fail "the imported operation is private";
       call ~library t e name args
     | _ -> fail "expected the checked provider for this call")
  | Make _ | Pair _ -> fail "expected a value of a type that Vox can check next to machine integers"
  | Apply (slot, args) ->
    let head = sub { e with term = Var slot; ty = Arrow (List.map (fun (a : expr) -> a.ty) args @ [ e.ty ]) } in
    node (Apply (head, List.map sub args))
  | Not | Function _ | Lambda _ | Cases _ ->
    fail "next to integer arithmetic, pass a function only to an earlier one of this file without a contract, and prove nothing by hand"

and primitive t e ~name ~family ~wraps (args : Resolved.expr list) : Resolved.node option =
  let like node : Resolved.expr = { node; source = e } in
  let yes = like (Resolved.Boolean true) and no = like (Resolved.Boolean false) in
  let one (x : Resolved.expr) = match x.node with Integer n -> Z.equal (Z.abs n) Z.one | _ -> false in
  let constant (x : Resolved.expr) = match x.node with Integer _ -> true | _ -> false in
  let sum op (left : Resolved.expr) (right : Resolved.expr) : Resolved.node =
    match right.node with
    | Integer n when one right ->
      let step = if (op = Resolved.Plus) = (Z.sign n > 0) then Resolved.Up else Down in
      Step { step; wraps; operand = left }
    | _ -> Arithmetic { op; wraps; left; right } in
  let is tag operand = like (Is { tag; operand }) in
  (* Each side is a name, a field of one, or a constructor. *)
  let rec same (a : Resolved.expr) (b : Resolved.expr) tags =
    match a.node, b.node, tags with
    | _, Make (tag, []), _ -> is tag a
    (* The last test is about [b], because [a] had none of the constructors before. *)
    | Make (tag, []), _, _ | _, _, [ tag ] -> is tag b
    | _, _, tag :: rest -> like (Choose (is tag a, is tag b, same a b rest))
    | _, _, [] -> yes in
  let tags = match args with
    | x :: _ when Layouts.is_enumeration t.layouts (Resolved.ty x) -> Option.map (List.map fst) (Layouts.choices t.layouts (Resolved.ty x))
    | _ -> None in
  match name, args with
  | "=", [ a; b ] when tags <> None -> Some (same a b (Option.get tags)).node
  | _ when tags <> None -> None
  | "/", [ left; right ] -> Some (Divide { part = Quotient; left; right })
  | "mod", [ left; right ] -> Some (Divide { part = Remainder; left; right })
  | "*", [ operand; { node = Integer factor; _ } ] when not (constant operand) ->
    Some (Scale { factor; swapped = false; operand })
  | "*", [ { node = Integer factor; _ }; operand ] -> Some (Scale { factor; swapped = true; operand })
  | "*", [ a; b ] -> Some (Multiply (a, b))
  | "~-", [ x ] -> Some (sum Minus (like (Integer Z.zero)) x)
  | "+", [ a; b ] when one a && not (constant b) -> Some (sum Plus b a)
  | "+", [ a; b ] -> Some (sum Plus a b)
  | "-", [ a; b ] -> Some (sum Minus a b)
  | "Iarray.length", [ a ] -> Some (Length a)
  | "^", [ size; a; b ] -> Some (Join (size, a, b))
  | "String.sub", [ s; from; size ] -> Some (Slice (s, from, size))
  | "depth", [ a ] -> Some (Depth a)
  | ("Char.code" | "Char.chr"), [ a ] -> Some a.node
  | "Iarray.get", [ a; i ] -> Some (Read (a, i))
  | "not", [ a ] -> Some (Choose (a, no, yes))
  | "&&", [ a; b ] -> Some (Choose (a, b, no))
  | "||", [ a; b ] -> Some (Choose (a, yes, b))
  | "=", [ a; b ] when family = Some "bool" -> Some (Choose (a, b, like (Choose (b, no, yes))))
  | _, [ a; b ] when family = Some "int" ->
    (match name with
     | "<" -> Some (Compare (Less, a, b))
     | "<=" -> Some (Compare (At_most, a, b))
     | ">" -> Some (Compare (Less, b, a))
     | ">=" -> Some (Compare (At_most, b, a))
     | "=" -> Some (Compare (Equal, a, b))
     | "<>" -> Some (Choose (like (Compare (Equal, a, b)), no, yes))
     | _ -> None)
  | _ -> None

and call ?library t e name args =
  let functions = match library with Some l -> l.Resolved.definitions | None -> t.functions in
  let mine = if library = None then List.find_opt (fun f -> f.name = name) t.current else None in
  match if mine = None then List.assoc_opt name functions else None with
  | None when mine <> None ->
    let f = Option.get mine in
    if List.map Resolved.ty args <> f.inputs || e.ty <> f.output then
      fail t e.span "expected a full call of %s at its own types" (Text.dotted name);
    { node = Again { callee = name; guard = Option.map (fun r -> List.assoc r.predicate functions) (rule Requires f); args }; source = e }
  | None -> fail t e.span "expected an earlier function"
  | Some { body = Entry _ | Search _; _ } -> fail t e.span "use a search or validated call as an entry point"
  | Some { body = Fold _; _ } -> fail t e.span "use a fold as an entry point, not a scalar helper"
  | Some callee ->
    let inputs = List.map Resolved.ty args in
    (* A rule of another module only knows scalars. *)
    let admissible = if library = None then Layouts.supported t.layouts else Fragment.scalar in
    let types = Instance.arguments ~admissible callee.func inputs e.ty in
    match types with
    | Some types when (match callee.body with Compute _ -> true | _ -> library = None && makes callee.func) ->
      let guard = Option.map (fun r -> List.assoc r.predicate functions) (rule Requires callee.func) in
      { node = Call { callee; types; guard; args; library }; source = e }
    | Some _ ->
      let what = if callee.func.output = string then "a string" else "an array" in
      fail t e.span "Vox can't use %s that %s makes with a loop here yet. Say what is true of each element with [@@vox.ensures_each]" what (Text.dotted callee.func.name)
    | None -> fail t e.span "expected a full call with consistent scalar types"

(* The rest of a case, with the parts that its pattern names. *)
and naming (scope : scope) names read =
  let add (scope, parts) (slot, (part : Resolved.expr)) =
    let ty = Resolved.ty part in
    match part.node with
    | Var model -> (slot, (ty, model)) :: scope, parts
    | _ -> (slot, (ty, slot)) :: scope, (slot, part) :: parts in
  let scope, parts = List.fold_left add (scope, []) names in
  let bind (body : Resolved.expr) (slot, part) = { body with Resolved.node = Bind (Some slot, part, body) } in
  List.fold_left bind (read scope) parts

and choice t scope ~follow (e : expr) (subject : expr) cases : Resolved.expr =
  if not (List.for_all (Layouts.supported t.layouts) (match subject.ty with Tuple parts -> parts | ty -> [ ty ])) then
    fail t subject.span "expected a value of a type that Vox can check in this match";
  (* Each part of a tuple that is only built for the match has a place of its own. *)
  let rec whole p = match p.shape with Product _ | Any -> false | Or (p, q) -> whole p || whole q | _ -> true in
  let parts, tuple = match subject.term with
    | Pair parts when not (List.exists (fun c -> whole c.pattern) cases) -> parts, true
    | _ -> [ subject ], false in
  let part (e : expr) =
    let value = read t scope e in
    let rec settled (value : Resolved.expr) = match value.node with Var _ -> true | Field { base; _ } -> settled base | _ -> false in
    if settled value then value, None else let slot = unused t in { value with node = Var slot }, Some (slot, value) in
  let places, named = List.split (List.map part parts) in
  let outer = List.map Decide.root places in
  let decide =
    { Decide.file = t.file; layouts = t.layouts; fresh = (fun () -> unused t); guarded = (fun i -> (List.nth cases i).guard <> None) } in
  let rec together p = match p.shape with
    | Product ps -> Decide.all decide (List.combine places ps)
    | Or (p, q) -> together p @ together q
    | _ -> Decide.nothing in
  let rows i c =
    let answers = if tuple then together c.pattern else Decide.read decide (List.hd places) c.pattern in
    if c.guard <> None then Decide.distinct decide c.pattern answers;
    List.map (Decide.row i) answers in
  let tree = Decide.tree decide ~span:e.span ~taken:outer (List.concat (List.mapi rows cases)) in
  let labels =
    List.filter (Decide.shared ~outer tree) (List.init (List.length cases) Fun.id) |> List.mapi (fun i case -> case, t.labels + i) in
  t.labels <- t.labels + List.length labels;
  let body case names = naming scope names (fun scope -> follow scope (List.nth cases case).body) in
  let rec write : Decide.tree -> Resolved.expr = function
    | Reached { case; names; next } ->
      let c = List.nth cases case in
      let body = match List.assoc_opt case labels with
        | Some label -> { Resolved.node = Otherwise label; source = c.body }
        | None -> body case names in
      (match c.guard, next with
       | Some guard, Some next ->
         if guard.ty <> bool then Issue.unsupported ~file:t.file guard.span "expected a Boolean guard";
         let test = naming scope names (fun scope -> read t scope guard) in
         { node = Choose (test, body, write next); source = e }
       | _ -> body)
    | Choice { place; arms } ->
      let arms = List.map (fun (tag, slots, tree) -> tag, slots, write tree) arms in
      match arms with
      | [ ("true", _, yes); (_, _, no) ] when Resolved.ty place = bool -> { node = Choose (place, yes, no); source = e }
      | _ -> { node = Switch { subject = place; arms }; source = e } in
  let result = write tree in
  let share (result : Resolved.expr) (case, label) : Resolved.expr =
    { result with node = Share { label; default = body case (List.assoc case (Decide.reached tree)); body = result } } in
  let result = List.fold_left share result (List.rev labels) in
  t.labels <- t.labels - List.length labels;
  let name result = function
    | None -> result
    | Some (slot, value) -> Resolved.name slot value result in
  { (List.fold_left name result (List.rev named)) with source = e }

(* What a parallel callback gives. An exception is an outcome of the whole call here, and never a
   value that the rest of the callback could use. *)
let rec reply t scope (e : expr) : Resolved.expr =
  let node node : Resolved.expr = { node; source = e } in
  match e.term with
  | Raise { message = Some message; _ } -> node (Fail message)
  | If (test, yes, no) ->
    let test = read t scope test in
    let yes = reply t scope yes in
    node (Choose (test, yes, reply t scope no))
  | Assert { test; body; _ } ->
    if test.ty <> bool then Issue.unsupported ~file:t.file test.span "expected a Boolean assertion";
    let test = read t scope test in
    node (Assert (test, reply t scope body))
  | Let (p, value, body) when not (simple p) -> reply t scope { e with term = Match (value, [ plainly p body ]) }
  | Let (p, value, body) ->
    let value = read t scope value in
    node (Bind (Resolved.slot p, value, reply t (bind t scope p) body))
  | Match (subject, cases) -> choice t scope ~follow:(reply t) e subject cases
  | _ -> node (Succeed (read t scope e))

(* A function by cases matches on its last argument. A parameter can also be a pattern. *)
let direct f =
  let unused = ref (unused_slot f) in
  let argument ty =
    let slot = !unused in
    incr unused;
    { shape = Bind { slot; name = "arg" }; pattern_type = ty; pattern_span = f.span }, { term = Var slot; ty; span = f.span } in
  let f, body =
    match f.body with
    | Expression body -> f, body
    | Function_cases cases ->
      let pattern, value = argument (List.nth f.inputs (List.length f.inputs - 1)) in
      { f with params = f.params @ [ pattern ] }, { term = Match (value, cases); ty = f.output; span = f.span } in
  let unpack p (params, body) =
    if simple p then p :: params, body
    else
      let pattern, value = argument p.pattern_type in
      pattern :: params, { body with term = Match (value, [ plainly p body ]) } in
  let params, body = List.fold_right unpack f.params ([], body) in
  { f with params; body = Expression body }, body

(* A loop over an array parameter. *)
let traverse t scope ?map (e : expr) { operation; length; index; body; _ } : Resolved.body =
  let fail span message = fail t span "%s" message in
  let array =
    match (read t scope length).node with
    | Length { node = Var slot; _ } -> slot
    | _ -> fail length.span "take the length of an array or a string, as in String.length s. No other length works here yet" in
  let positive (name, setting) =
    match setting with
    | Fixed n when Z.sign n <= 0 -> fail e.span (Printf.sprintf "expected a positive constant for ~%s" name)
    | _ -> () in
  (match operation with
   | Parallel s | Fill { ranges = Some s; _ } -> List.iter positive [ "jobs", s.jobs; "grain", s.grain ]
   | _ -> ());
  let inner = bind t scope index in
  if index.pattern_type <> int then fail index.pattern_span "expected an integer callback position";
  let name p = Resolved.slot p in
  let text = match length.term with Primitive { args = a :: _; _ } -> a.ty = string && e.ty <> string | _ -> false in
  (match operation with
   | (Tabulate | Fill _ | Parallel _) when text -> fail length.span "a string can be longer than any array, so its length can't be the length of one"
   | _ -> ());
  match operation, name index with
  | Parallel _, _ when map <> None ->
    Map { array; mapped = Option.get map }
  | Search search, Some index ->
    let item = match length.term with Primitive { args = a :: _; _ } -> Fragment.element a.ty | _ -> int in
    if e.ty <> Search.output search item || body.ty <> bool then
      fail e.span "expected a Boolean test and the corresponding search result";
    Search { search; array; index; test = read t inner body }
  | Search _, None -> fail e.span "expected a Boolean test and the corresponding search result"
  | Fold { accumulator; seed; _ }, place ->
    let inner = bind t inner accumulator in
    (match place, name accumulator with
     | Some index, Some slot ->
       if List.exists (( <> ) e.ty) [ accumulator.pattern_type; seed.ty; body.ty ] then
         fail e.span "expected one accumulator type throughout the fold";
       let seed = read t scope seed in
       Fold { array; seed; index; accumulator = slot; step = read t inner body }
     | _ -> fail e.span "expected a position and accumulator binding")
  | Fill { initial; _ }, place ->
    if place = None then fail e.span "expected a complete series of stores to a private array";
    (* The initial value must be safe to compute even if the loop never runs. *)
    let simple =
      match (read t scope initial).node with Var _ | Integer _ | Limit _ | Boolean _ -> true | _ -> false in
    if not (simple && (initial.ty = int || initial.ty = bool) && initial.ty = body.ty) then
      fail e.span "initialize the private array with a literal or an argument";
    Each { array; index = place; item = read t inner body }
  | Tabulate, place -> Each { array; index = place; item = read t inner body }
  | Parallel _, place -> Each { array; index = place; item = reply t inner body }

(* One function of a group. *)
let define t (func, source) =
  let span = func.span in
  t.next <- unused_slot func;
  let map = List.assoc_opt func.name t.maps in
  let scope = List.fold_left (fun scope p -> bind t scope p ~parameter:true ~any_element:(map <> None)) [] func.params in
  let loop = match source.term with Traverse loop -> Some loop | _ -> None in
  if map <> None && func.rules <> [] then fail t func.span "a pure data map already has its own pointwise result law";
  let result () =
    let item = Fragment.element func.output in
    (match loop with
     | Some { operation = Tabulate | Fill _ | Parallel _; _ } when not (Fragment.array func.output) ->
       fail t func.span "expected an immutable parallel result"
     | Some { operation = Search First_item; _ } ->
       (match func.output with
        | Data ("option", [ item ]) when Layouts.supported t.layouts item -> ()
        | _ -> fail t func.span "search for values of a type that Vox can check")
     | Some { operation = Tabulate | Fill _ | Parallel _; _ } when map <> None || Layouts.supported t.layouts item -> ()
     | _ when Layouts.supported t.layouts func.output -> ()
     | _ -> fail t func.span "return a value of a type that Vox can check next to machine integers");
    match func.check, loop with
    | Some (path, span), Some { operation = Search _; _ } ->
      Issue.unsupported ~file:(Option.value path ~default:t.file) span
        "a search may find no match. Name its criterion instead of requiring true"
    | Some (path, span), _ when item <> bool ->
      Issue.unsupported ~file:(Option.value path ~default:t.file) span "[@@vox.check] requires a Boolean property"
    | _ -> () in
  let body : Resolved.body =
    if func.entry then Entry.read ~file:t.file t.functions func source
    else begin
      result ();
      match loop with
      | Some loop -> traverse t scope ?map source loop
      | None -> Compute (read t scope source)
    end in
  let again (e : Resolved.expr) = match e.node with Again _ -> true | _ -> false in
  let func = { func with recursive = List.exists (Resolved.exists again) (Resolved.parts body) } in
  if func.recursive && Resolved.loops body then fail t span "a function that calls itself can't be a loop over an array too";
  let sums (e : Resolved.expr) =
    match e.node with
    | Arithmetic _ | Scale _ | Multiply _ -> true
    | Integer n -> Z.gt (Z.abs n) Z.one
    | Call { callee; _ } -> callee.linear
    | _ -> false in
  let from_rule (_, r) = (List.assoc r.predicate t.functions).Resolved.linear in
  let from_worker = match body with Entry { worker; _ } -> worker.linear | _ -> false in
  let clauses = List.map (fun (_, r) -> (List.assoc r.predicate t.functions).Resolved.given) func.rules in
  let given, context =
    match body with
    | Entry { validator; worker; _ } ->
      let given = Promise.merge [ validator.given; worker.given ] in
      given, Promise.merge ((given :: clauses) @ [ worker.context ])
    | _ -> let given = Promise.needed body in given, Promise.merge (given :: clauses) in
  let characters = Layouts.characters t.layouts func in
  if characters then t.literals <- Z.of_int 255 :: t.literals;
  let linear =
    func.recursive || characters || (t.offers && Promise.hidden func body) || from_worker || List.exists (Resolved.exists sums) (Resolved.parts body) || List.exists from_rule func.rules in
  { Resolved.func; source; body; group = [ func.name ]; structure = None; linear; given; context }

(* Add functions that need each other. *)
let add t fs =
  let read = List.map direct fs in
  t.current <- (match fs with [ { recursive = false; _ } ] -> [] | _ -> List.map fst read);
  let definitions = List.map (define t) read in
  let definitions =
    match definitions with
    | [ _ ] -> definitions
    | _ ->
      let merged f = Promise.merge (List.map f definitions) in
      let given = merged (fun (d : Resolved.definition) -> d.given) and context = merged (fun (d : Resolved.definition) -> d.context) in
      let group = List.map (fun f -> f.name) fs in
      List.map (fun (d : Resolved.definition) -> { d with group; given; context; func = { d.func with recursive = true } }) definitions in
  let definitions = Resolved.structured definitions in
  (match definitions with
   | first :: second :: _ when first.structure = None ->
     fail t first.func.span "%s and %s need each other. Each has to match on an argument first, and pass on a part of it"
       (Text.dotted first.func.name) (Text.dotted second.func.name)
   | _ -> ());
  t.functions <- List.rev_map (fun (d : Resolved.definition) -> d.func.name, d) definitions @ t.functions
