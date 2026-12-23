(* Resolve the functions of a module that computes with machine integers. *)
open Program

type t = {
  file : string;
  target : Target.t;
  records : data list;
  libraries : Resolved.library list;  (* Those that this module uses itself. *)
  offers : bool;  (* Other modules rely on the rules of this one. *)
  maps : (string * Data_map.t) list;  (* The workers that only apply a data function. *)
  mutable functions : (string * Resolved.definition) list;  (* The latest first. *)
  mutable literals : Z.t list;
  mutable next : int;  (* A slot that the function doesn't use yet. *)
  mutable unwraps : bool;  (* Some function uses [Option.get]. *)
}

type scope = (int * (ty * int)) list  (* The slot in the source, its type and the slot in the model. *)

let make ?(libraries = []) ?(offers = false) ~file ~records ~maps target =
  { libraries; offers; file; target; records; maps; functions = []; literals = []; next = 0; unwraps = false }
let fail t span format = Issue.unsupported ~file:t.file span format
let unused t = let slot = t.next in t.next <- slot + 1; slot
let is_true value (e : expr) = e.term = Make ({ family = "bool"; tag = string_of_bool value }, [])

let plainly pattern body = { pattern; guard = None; admitted = None; body }

let bind t ?(any_element = false) (scope : scope) p : scope =
  let element = Fragment.element p.pattern_type in
  match p.shape with
  | Bind _ | Any when not (Records.supported t.records element || (any_element && Fragment.array p.pattern_type)) ->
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
    if e.ty <> int then fail "expected int as the result of Option.get";
    t.unwraps <- true;
    node (Unreachable { missing_option = true })
  | Unreachable { test; _ } ->
    if not (is_true false test) then
      Issue.unsupported ~file:t.file test.span "use assert condition followed by a semicolon and the result";
    node (Unreachable { missing_option = false })
  | Let (p, value, body) when not (Patterns.simple p) -> sub { e with term = Match (value, [ plainly p body ]) }
  | Let (p, value, body) ->
    let value = sub value in
    let body = read t (bind t scope p) body in
    node (Bind (Resolved.slot p, value, body))
  | Match (subject, cases) -> choice t scope ~follow:(read t) e subject cases
  | Make ({ tag; _ }, []) when Records.tags t.records e.ty <> None -> node (Tag tag)
  | Integer n ->
    if Z.lt n t.target.minimum || Z.gt n t.target.maximum then fail "integer literal outside the captured target";
    if Z.gt (Z.abs n) Z.one then t.literals <- n :: t.literals;
    node (Integer n)
  | Smallest -> node (Limit Down)
  | Largest -> node (Limit Up)
  | Make ({ family = "bool"; tag }, _) -> node (Boolean (tag = "true"))
  | Make ({ family = "option"; _ }, args) ->
    if not (Fragment.option e.ty && Records.value t.records e.ty) then fail "an option must contain a scalar";
    node (Optional (match args with [] -> None | arg :: _ -> Some (sub arg)))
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
  | Traverse { operation = Tabulate | Fill _; _ } -> fail "return the immutable array directly, without nesting"
  | Traverse { operation = Parallel _; _ } -> fail "return Parallel.init directly, without nesting or cancellation"
  | Raise _ -> fail "invalid_arg is supported only as a callback outcome"
  | Record { base; fields; record; _ } ->
    let known = match Records.record t.records e.ty with
      | Some d when d.data_name = record.family -> d
      | _ -> fail "expected a record with a known scalar layout" in
    let update (b : expr) =
      if b.ty <> e.ty then fail "a checked update cannot change the record type";
      sub b in
    let base = Option.map update base in
    let field ty (value : expr) =
      if value.ty <> ty then Issue.unsupported ~file:t.file value.span "field expression has the wrong type";
      sub value in
    let fields = List.map2 (fun ty value -> Option.map (field ty) value) (Records.fields known) fields in
    node (Record { record = known; base; fields })
  | Field { base; index; record; _ } ->
    (match Records.record t.records base.ty with
     | Some known when known.data_name = record.family && List.nth_opt (Records.fields known) index = Some e.ty ->
       node (Field { record = known; index; base = sub base })
     | _ -> fail "expected a typed field of a scalar record parameter")
  | Schedule_call _ -> fail "use labelled arguments only in a validated parallel call"
  | Import { unit_name; name; args; _ } ->
    let args = List.map sub args in
    (match List.find_opt (fun (l : Resolved.library) -> l.library = unit_name) t.libraries with
     | Some library when List.mem_assoc name library.definitions ->
       if not (List.assoc name library.definitions).func.public then fail "the imported operation is private";
       call ~library t e name args
     | _ -> fail "expected the checked provider for this call")
  | Make _ | Not | Function _ | Lambda _ | Cases _ | Pair _ | Apply _ ->
    fail "expected a scalar expression, a local call or an immutable array read"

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
    | _, Tag tag, _ -> is tag a
    (* The last test is about [b], because [a] had none of the constructors before. *)
    | Tag tag, _, _ | _, _, [ tag ] -> is tag b
    | _, _, tag :: rest -> like (Choose (is tag a, is tag b, same a b rest))
    | _, _, [] -> yes in
  let tags = match args with x :: _ -> Records.tags t.records (Resolved.ty x) | [] -> None in
  match name, args with
  | "=", [ a; b ] when tags <> None -> Some (same a b (Option.get tags)).node
  | _ when tags <> None -> None
  | "/", [ a; b ] -> Some (Divide (a, b))
  | "*", [ operand; { node = Integer factor; _ } ] when not (constant operand) ->
    Some (Scale { factor; swapped = false; operand })
  | "*", [ { node = Integer factor; _ }; operand ] -> Some (Scale { factor; swapped = true; operand })
  | "*", _ -> fail t e.span "multiply by an integer literal on either side"
  | "~-", [ x ] -> Some (sum Minus (like (Integer Z.zero)) x)
  | "+", [ a; b ] when one a && not (constant b) -> Some (sum Plus b a)
  | "+", [ a; b ] -> Some (sum Plus a b)
  | "-", [ a; b ] -> Some (sum Minus a b)
  | "Iarray.length", [ a ] -> Some (Length a)
  | "Char.code", [ a ] -> Some a.node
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
  match List.assoc_opt name functions with
  | None -> fail t e.span "expected an earlier function"
  | Some { body = Entry _ | Search _; _ } -> fail t e.span "use a search or validated call as an entry point"
  | Some { body = Fold _; _ } -> fail t e.span "use a fold as an entry point, not a scalar helper"
  | Some callee ->
    let inputs = List.map Resolved.ty args in
    let types = Instance.arguments ~admissible:(Records.scalar t.records) callee.func inputs e.ty in
    match types with
    | Some types when not (Fragment.array callee.func.output) ->
      let guard = Option.map (fun r -> List.assoc r.predicate functions) (rule Requires callee.func) in
      { node = Call { callee; types; guard; args; library }; source = e }
    | _ -> fail t e.span "expected a full call with consistent scalar types"

and choice t scope ~follow (e : expr) subject cases : Resolved.expr =
  if Fragment.option subject.ty then { node = optional t scope ~follow e subject cases; source = e }
  else tested t scope ~follow e subject cases

(* The rest of a case, with the parts that its pattern names. *)
and naming (scope : scope) (names : (int * Resolved.expr) list) read =
  let add (scope, parts) (slot, (part : Resolved.expr)) =
    let ty = Resolved.ty part in
    match part.node with
    | Var model -> (slot, (ty, model)) :: scope, parts
    | _ -> (slot, (ty, slot)) :: scope, (slot, part) :: parts in
  let scope, parts = List.fold_left add (scope, []) names in
  let bind (body : Resolved.expr) (slot, part) = { body with Resolved.node = Bind (Some slot, part, body) } in
  List.fold_left bind (read scope) parts

(* Everything that has to hold for a case: its pattern first, and then its guard. *)
and asks t scope place p names guard tests =
  let guard = Option.map (fun guard -> naming scope names (fun scope -> read t scope guard)) guard in
  Patterns.every place p (tests @ Option.to_list guard)

(* Try one case after another. The last one needs no test. *)
and tested t scope ~follow (e : expr) subject cases =
  let part (e : expr) =
    let value = read t scope e in
    match value.node with
    | Var _ -> value, None
    | _ -> let slot = unused t in { value with node = Var slot }, Some (slot, value) in
  let parts, tuple = match subject.term with Pair parts -> parts, true | _ -> [ subject ], false in
  let places, named = List.split (List.map part parts) in
  let pattern p =
    let read = Patterns.read ~file:t.file t.records in
    match p.shape with
    | _ when not tuple -> read (List.hd places) p
    | Product ps when List.compare_lengths ps places = 0 ->
      List.fold_left Patterns.join Patterns.anything (List.map2 read places ps)
    | Any -> Patterns.anything
    | _ -> fail t p.pattern_span "expected a pattern for each part" in
  let rec chain = function
    | [] -> fail t e.span "expected an exhaustive match"
    | (c : case) :: rest ->
      let { Patterns.tests; names } = pattern c.pattern in
      let test = asks t scope (List.hd places) c.pattern names c.guard tests in
      let body = naming scope names (fun scope -> follow scope c.body) in
      match test with
      | Some test when rest <> [] -> { body with node = Choose (test, body, chain rest) }
      | _ -> body in
  let name (body : Resolved.expr) = function
    | None -> body
    | Some (slot, value) -> { body with Resolved.node = Bind (Some slot, value, body) } in
  List.fold_left name { (chain cases) with source = e } (List.rev named)

(* Match an option of a scalar. Each constructor may have guarded cases before its last one,
   and a wildcard may end the whole match. *)
and optional t scope ~follow (e : expr) subject cases =
  let ty = subject.ty in
  if not (Fragment.option ty && Records.value t.records ty) then
    fail t subject.span "expected an option of a scalar in this match";
  let argument = read t scope subject in
  let payload_type = match ty with Data (_, [ t ]) -> t | _ -> assert false in
  let parts c = match c.pattern.shape with Case { parts; _ } -> parts | _ -> [] in
  let covered group = match group with c :: _ -> c.guard = None && List.for_all Patterns.simple (parts c) | [] -> false in
  (* The groups hold the latest case first. *)
  let sort (none, some, default) c =
    let fail message = fail t c.pattern.pattern_span "%s" message in
    if c.pattern.pattern_type <> ty then fail "option pattern has a different type from its subject";
    Option.iter (fun (g : expr) ->
      if g.ty <> bool then Issue.unsupported ~file:t.file g.span "expected a Boolean guard") c.guard;
    if default <> None then fail "put the default at the end of an option match";
    let add fields group parts =
      if List.map (fun p -> p.pattern_type) parts <> fields then fail "wrong payload for this option constructor";
      if covered group then fail "a preceding arm already covers this constructor";
      c :: group in
    match c.pattern.shape with
    | Any when c.guard = None -> none, some, Some c.body
    | Case { constructor = { family = "option"; tag = "None" }; parts; _ } -> add [] none parts, some, default
    | Case { constructor = { family = "option"; tag = "Some" }; parts; _ } ->
      none, add [ payload_type ] some parts, default
    | _ -> fail "use None, Some or a final unguarded wildcard" in
  let none, some, default = List.fold_left sort ([], [], None) cases in
  let missing = List.length (List.filter (fun g -> not (covered g)) [ none; some ]) in
  if default = None && (none = [] || some = []) then fail t e.span "expected an exhaustive option match";
  if default <> None && missing = 0 then fail t e.span "both constructors already have a default";
  (* Every name for the payload means the one value that the match provides. *)
  let payload =
    let patterns = List.concat_map parts (List.rev some) in
    match List.find_map Resolved.slot patterns with
    | None when not (List.for_all Patterns.simple patterns) -> Some (unused t)
    | name -> name in
  let default = Option.map (follow scope) default in
  let share = missing = 2 in
  let otherwise : Resolved.expr option =
    if share then Option.map (fun (d : Resolved.expr) -> { d with node = Resolved.Otherwise }) default else default in
  let arm next c =
    let part slot : Resolved.expr = { node = Var slot; source = { subject with ty = payload_type } } in
    let place = Option.fold ~none:argument ~some:part payload in
    let read = Patterns.read ~file:t.file t.records place in
    let { Patterns.tests; names } = List.fold_left Patterns.join Patterns.anything
      (List.map read (if payload = None then [] else parts c)) in
    let body = naming scope names (fun scope -> follow scope c.body) in
    match asks t scope place c.pattern names c.guard tests, next with
    | Some test, Some (next : Resolved.expr) -> Some { body with node = Choose (test, body, next) }
    (* The compiler checked that the cases cover every value. *)
    | None, _ | _, None -> Some body in
  let group cases = Option.get (List.fold_left arm otherwise cases) in
  let none = group none in
  let some = group some in
  Resolved.Match { subject = argument; none; payload; some; shared = (if share then default else None) }

(* What a parallel callback gives. An exception is an outcome of the whole call here, and never a
   value that the rest of the callback could use. *)
let rec reply t scope (e : expr) : Resolved.expr =
  let node node : Resolved.expr = { node; source = e } in
  match e.term with
  | Raise message -> node (Fail message)
  | If (test, yes, no) ->
    let test = read t scope test in
    let yes = reply t scope yes in
    node (Choose (test, yes, reply t scope no))
  | Assert { test; body; _ } ->
    if test.ty <> bool then Issue.unsupported ~file:t.file test.span "expected a Boolean assertion";
    let test = read t scope test in
    node (Assert (test, reply t scope body))
  | Let (p, value, body) when not (Patterns.simple p) -> reply t scope { e with term = Match (value, [ plainly p body ]) }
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
    if Patterns.simple p then p :: params, body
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
    | _ -> fail length.span "expected the length of an immutable array parameter" in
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
  let text = match length.term with Primitive { args = a :: _; _ } -> a.ty = string | _ -> false in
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

let add t f =
  if f.recursive then fail t f.span "expected a nonrecursive machine function with a direct body";
  let func, source = direct f in
  t.next <- unused_slot func;
  let map = List.assoc_opt func.name t.maps in
  let scope = List.fold_left (fun scope p -> bind t scope p ~any_element:(map <> None)) [] func.params in
  let entry = match func.output with Data ("option", [ t ]) -> Fragment.array t | _ -> false in
  let loop = match source.term with Traverse loop -> Some loop | _ -> None in
  if map <> None && func.rules <> [] then fail t func.span "a pure data map already has its own pointwise result law";
  let result () =
    let item = Fragment.element func.output in
    (match loop with
     | Some { operation = Tabulate | Fill _ | Parallel _; _ } when not (Fragment.array func.output) ->
       fail t func.span "expected an immutable parallel result"
     | Some { operation = Search First_item; _ } ->
       (match func.output with
        | Data ("option", [ item ]) when Records.value t.records item -> ()
        | _ -> fail t func.span "search for integers, Booleans or optional values of either")
     | Some { operation = Tabulate | Fill _ | Parallel _; _ } when map <> None || Records.supported t.records item -> ()
     | _ when Records.supported t.records func.output -> ()
     | _ -> fail t func.span "return a scalar or an option containing a scalar");
    match func.check, loop with
    | Some (path, span), Some { operation = Search _; _ } ->
      Issue.unsupported ~file:(Option.value path ~default:t.file) span
        "a search may find no match. Name its criterion instead of requiring true"
    | Some (path, span), _ when item <> bool ->
      Issue.unsupported ~file:(Option.value path ~default:t.file) span "[@@vox.check] requires a Boolean property"
    | _ -> () in
  let body : Resolved.body =
    if entry then Entry.read ~file:t.file t.functions func source
    else begin
      result ();
      match loop with
      | Some loop -> traverse t scope ?map source loop
      | None -> Compute (read t scope source)
    end in
  let sums (e : Resolved.expr) =
    match e.node with
    | Arithmetic _ | Scale _ -> true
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
  let characters = Fragment.mentions (fun t -> t = char || t = string) func in
  if characters then t.literals <- Z.of_int 255 :: t.literals;
  let linear =
    characters || (t.offers && Promise.hidden func body) || from_worker || List.exists (Resolved.exists sums) (Resolved.parts body) || List.exists from_rule func.rules in
  t.functions <- (f.name, { Resolved.func; source; body; linear; given; context }) :: t.functions
