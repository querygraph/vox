(* Find a proof about each function by following every path through it.

   The search reads the same resolved program as the model. A continuation receives the value
   of an expression and what is known on the path. The kernels check every proof, so a mistake
   here can only lose one. *)
open Program

type t = {
  file : string;
  target : Target.t;
  records : data list;
  functions : (string * Resolved.definition) list;
  copies : int;
  mutable cases : int;  (* How many more paths may be followed. *)
  mutable names : int;
  mutable ranges : (string * Goal.t) list;  (* Theorems that a final call can reuse. *)
}

(* The function that is being proved. *)
type subject = { goal : Goal.t; arguments : Path.value list; body : expr }

type environment = {
  locals : (int * Path.value) list;
  otherwise : (Resolved.expr * environment) option;
}

type continuation =
  | Result  (* The value is what the function returns. *)
  | Named of (Path.value -> Path.t -> string)  (* It gets a name, so later steps can share it. *)
  | Then of (Path.value -> Path.t -> string)

let make ~file ~cases ~records target functions =
  { file; target; records; functions; copies = cases; cases; names = 0; ranges = [] }

let fresh t = t.names <- t.names + 1; Text.indexed "q" t.names
let pair a b = Text.product [ a; b ]
let lambda name body = Printf.sprintf "(λ %s. %s)" name body
let bind slot value env = match slot with None -> env | Some slot -> { env with locals = (slot, value) :: env.locals }

let integer : Path.value -> Term.t = function Int x -> x | _ -> invalid_arg "expected an integer"
let buffer : Path.value -> Path.buffer = function Buffer b -> b | _ -> invalid_arg "expected an array"

(* Each path is one line of the proof. *)
let leaf t s proof =
  if t.cases <= 0 then
    Issue.resource ~file:t.file s.goal.func.span "machine proof needs more execution paths, raise --cases";
  t.cases <- t.cases - 1;
  "\n    " ^ proof

let fail t s ?missing ~at path reason =
  Explain.failure ~file:t.file ~records:t.records t.target t.functions s.goal s.arguments path missing ~at reason

let at_most t s ~at (path : Path.t) reason a b =
  match Goal.prove s.goal path.order a b with
  | Some proof -> proof
  | None -> fail t s ~missing:(a, b) ~at path reason

let interval t s ~at (path : Path.t) lo x hi reason =
  let prove = at_most t s ~at path reason in
  let above = prove lo x in
  let below = prove x hi in
  pair above below

let fits t s ~at path x = interval t s ~at path Path.low x Path.high "a result within min_int and max_int"

(* Show that a test succeeds here, or that this path is impossible. *)
let truth t s ~at reason (value : Path.value) (path : Path.t) accept =
  let otherwise () =
    match Order.contradiction (Goal.refine s.goal path.order None) with
    | Some proof -> leaf t s proof
    | None -> fail t s ~at path reason in
  match value with
  | Bit true -> accept "refl"
  | Opaque name ->
    (match Path.bit path name with Some (true, proof) -> accept proof | _ -> otherwise ())
  | _ -> otherwise ()

(* Assume some inequalities. The path may turn out to be impossible. *)
let assume t s path inequalities follow =
  let facts = List.map (fun (left, right) : Order.fact -> { left; right; proof = fresh t }) inequalities in
  let path = Path.extend path facts in
  let proof = match Path.contradiction path with Some proof -> leaf t s proof | None -> follow path in
  List.fold_right (fun (f : Order.fact) proof -> lambda f.proof proof) facts proof

let choose t s (value : Path.value) path yes no =
  match value with
  | Bit true -> yes path
  | Bit false -> no path
  | Int _ | Optional _ | Row _ | Buffer _ -> invalid_arg "expected a Boolean"
  | Opaque name ->
    let branch bit follow =
      let p = fresh t in
      let proof =
        match Path.bit path name with
        | Some (known, proof) when known <> bit ->
          leaf t s (Text.app "Machine.conflict" (if bit then [ proof; p ] else [ p; proof ]))
        | _ -> follow (Path.record path name bit p) in
      lambda p proof in
    let yes = branch true yes in
    let no = branch false no in
    Printf.sprintf "(Machine.split %s %s %s)" name yes no

(* Give a computed value a name, with the bounds that later steps will want. *)
let name_value t s z (path : Path.t) checked =
  let x = Term.atom (fresh t) in
  let within = Option.map (fun proof -> fresh t, proof) checked in
  let facts = Option.fold ~none:[] ~some:(fun (h, _) -> Path.within Path.low x Path.high h) within in
  let bound upper =
    match Limits.endpoint path.order s.goal.anchors z ~upper with
    | None -> None
    | Some n ->
      let limit = Digits.constant n in
      if Z.gt (Z.abs n) Z.one then Goal.anchor s.goal limit.base n;
      (* Report a proof that is too large only if a later step uses this bound. The choice
         of facts must not depend on the budget. *)
      let proof =
        match if upper then Order.prove path.order z limit else Order.prove path.order limit z with
        | proof -> Option.map Result.ok proof
        | exception Certificate.Large n -> Some (Error n) in
      let hint proof : Order.fact * _ * _ =
        let left, right = if upper then x, limit else limit, x in
        { left; right; proof = fresh t ^ "h" }, proof, n in
      Option.map hint proof in
  let below = bound false in
  let above = bound true in
  let hints = List.filter_map Fun.id [ below; above ] in
  let exact = match hints with [ (_, _, a); (_, _, b) ] -> Z.equal a b | _ -> false in
  let same = Text.app "Machine.same" [ Term.show x ] in
  let spelled : Order.fact list =
    if exact then [] else [ { left = x; right = z; proof = same }; { left = z; right = x; proof = same } ] in
  let remember ((f : Order.fact), proof, _) body =
    if not (Text.contains f.proof body) then body
    else
      match proof with
      | Error n -> raise (Certificate.Large n)
      | Ok proof ->
        Text.app "Linear.remember" [ Term.show f.left; Term.show f.right; proof; lambda f.proof body ] in
  let scope body =
    let body = List.fold_right remember hints body in
    let body =
      match within with
      | None -> body
      | Some (h, proof) ->
        Text.app "Linear.within" [ Target.low; Target.high; Term.show x; proof; lambda h body ] in
    Printf.sprintf "(let %s = %s in %s)" (Term.show x) (Term.show z) body in
  x, Path.extend path (facts @ List.map (fun (f, _, _) -> f) hints @ spelled), scope

let rec continue t s k value path =
  match k with
  | Result -> result t s value path
  | Named follow | Then follow -> follow value path

(* The claims about a returned value. *)
and result t s value path =
  let f = s.goal.func and at = s.body in
  if f.check <> None then truth t s ~at "a true result on this path" value path (leaf t s)
  else begin
    let safe =
      match Goal.validity t.records f.output, value with
      | Some _, (Optional (Some (Int x)) | Int x) -> fits t s ~at path x
      | Some _, Row (_, values) ->
        let integer : Path.value -> _ = function Int x -> Some (fits t s ~at path x) | _ -> None in
        (match List.filter_map integer values with [ one ] -> one | proofs -> Text.product proofs)
      | _ -> "tt" in
    match rule Ensures f with
    | None -> leaf t s safe
    | Some r ->
      let holds ok path = truth t s ~at ("postcondition " ^ r.predicate) ok path (leaf t s) in
      pair safe (enter t s (List.assoc r.predicate t.functions) (s.arguments @ [ value ]) path (Then holds))
  end

and enter t s (callee : Resolved.definition) arguments path k =
  let locals = List.fold_left2 (fun env p v -> bind (Resolved.slot p) v env) { locals = []; otherwise = None } in
  eval t s callee.body (locals callee.func.params arguments) path k

(* Evaluate from left to right, and pass on all the values. *)
and all ?(named = false) t s args env path follow =
  let rec go values args path =
    match args with
    | [] -> follow (List.rev values) path
    | arg :: rest ->
      let next value path = go (value :: values) rest path in
      eval t s arg env path (if named then Named next else Then next) in
  go [] args path

and eval t s (e : Resolved.expr) env path k =
  let give value = continue t s k value path in
  match e.node with
  | Var slot -> give (List.assoc slot env.locals)
  | Boolean b -> give (Bit b)
  | Limit step -> give (Int (if step = Down then Path.low else Path.high))
  | Integer n ->
    let value = Digits.literal n in
    if Z.gt (Z.abs n) Z.one then Goal.anchor s.goal value.base n;
    give (Int value)
  | Unreachable { missing_option } ->
    fail t s ~at:e.source path (if missing_option then "a present value in Option.get" else "an unreachable branch")
  | Assert (test, body) ->
    let confirm ok path = truth t s ~at:e.source "a true assertion" ok path (fun proof -> pair proof (eval t s body env path k)) in
    eval t s test env path (Then confirm)
  | Bind (slot, value, body) ->
    eval t s value env path (Named (fun x path -> eval t s body (bind slot x env) path k))
  | Optional None -> give (Optional None)
  | Optional (Some a) -> eval t s a env path (Then (fun v path -> continue t s k (Optional (Some v)) path))
  | Otherwise ->
    let default, outer = Option.get env.otherwise in
    eval t s default outer path k
  | Match { subject; none; payload; some; shared } ->
    (* The default runs with the variables of the match, but keeps what the tests found out. *)
    let inner = match shared with None -> env | Some default -> { env with otherwise = Some (default, env) } in
    let branch (value : Path.value) path =
      match value with
      | Optional None -> eval t s none inner path k
      | Optional (Some v) -> eval t s some (bind payload v inner) path k
      | _ -> invalid_arg "expected an option" in
    eval t s subject env path (Then branch)
  | Choose (test, yes, no) ->
    let follow branch path = eval t s branch env path k in
    eval t s test env path (Then (fun bit path -> choose t s bit path (follow yes) (follow no)))
  | Field { index; base; _ } ->
    let field (row : Path.value) path =
      match row with Row (_, values) -> continue t s k (List.nth values index) path | _ -> invalid_arg "expected a record" in
    eval t s base env path (Then field)
  | Record { record; base; fields } ->
    let build values path =
      let kept, values = match base, values with
        | Some _, Path.Row (_, kept) :: values -> kept, values
        | None, values -> [], values
        | _ -> invalid_arg "expected a record" in
      let rec fill i values fields =
        match fields, values with
        | [], _ -> []
        | None :: rest, _ -> List.nth kept i :: fill (i + 1) values rest
        | Some _ :: rest, v :: values -> v :: fill (i + 1) values rest
        | Some _ :: _, [] -> assert false in
      continue t s k (Row (record, fill 0 values fields)) path in
    all t s (Option.to_list base @ List.filter_map Fun.id fields) env path build
  | Scale { factor; swapped; operand } ->
    eval t s operand env path (Named (fun x path -> multiply t s ~at:e.source ~factor ~swapped (integer x) path k))
  | Step { step; wraps; operand } ->
    eval t s operand env path (Then (fun x path -> move t s ~at:e.source step ~wraps (integer x) path k))
  | Length a ->
    eval t s a env path (Then (fun a path -> continue t s k (Int (Path.length (buffer a))) path))
  | Arithmetic { op; wraps; left; right } ->
    integers t s left right env path (fun x y path -> arithmetic t s ~at:e.source op ~wraps x y path k)
  | Divide (a, b) -> integers t s a b env path (fun x y path -> divide t s ~at:e.source x y path k)
  | Compare (op, a, b) -> integers t s a b env path (fun x y path -> compare_ t s op x y path k)
  | Read (a, i) ->
    let read values path =
      match values with [ a; i ] -> read t s ~at:e.source (buffer a) (integer i) path k | _ -> assert false in
    all t s [ a; i ] env path read
  | Call { callee; guard; args; _ } ->
    all ~named:true t s args env path (fun args path -> call t s ~at:e.source callee guard args path k)

and integers t s a b env path follow =
  let both values path = match values with [ x; y ] -> follow (integer x) (integer y) path | _ -> assert false in
  all t s [ a; b ] env path both

and call t s ~at callee guard args path k =
  let name = callee.func.name in
  let reused =
    match k, List.assoc_opt name t.ranges with
    | Result, Some theorem when s.goal.range_only ->
      (* Only charge for the proofs that are needed. *)
      (try Goal.at_integers theorem ~caller:s.goal (List.map integer args) path.order
       with Certificate.Large _ -> None)
    | _ -> None in
  match reused, guard with
  | Some proof, _ -> leaf t s proof
  | None, None -> enter t s callee args path k
  | None, Some guard ->
    let requirement = Printf.sprintf "%s requires %s" name guard.func.name in
    let invoke ok path = truth t s ~at requirement ok path (fun proof -> pair proof (enter t s callee args path k)) in
    enter t s guard args path (Then invoke)

(* Name a sum once, so that later operations don't copy its spelling. *)
and share t s z path k checked =
  match k, checked with
  | Result, Some proof when s.goal.range_only -> leaf t s (Text.app "Linear.final" [ proof ])
  | Named follow, _ ->
    let x, path, scope = name_value t s z path checked in
    scope (follow (Int x) path)
  | _ ->
    let rest = continue t s k (Int z) path in
    match checked with
    | Some proof when not (s.goal.range_only && k = Result) -> pair proof rest
    | _ -> rest

and move t s ~at step ~wraps x path k =
  let value amount = Term.shift amount x in
  let case facts value = assume t s path facts (continue t s k (Int value)) in
  match step, wraps with
  | _, false ->
    let next = value (if step = Up then 1 else -1) in
    let proof = fits t s ~at path next in
    if next.parts <> None then share t s next path k (Some proof) else pair proof (continue t s k (Int next) path)
  | Up, true ->
    let inside = case [ value 1, Path.high ] (value 1) in
    pair inside (case [ Path.high, x ] Path.low)
  | Down, true ->
    let inside = case [ Term.shift 1 Path.low, x ] (value (-1)) in
    pair inside (case [ x, Path.low ] Path.high)

and arithmetic t s ~at op ~wraps x y path k =
  let z = Term.combine (match op with Plus -> Plus | Minus -> Minus) x y in
  if not wraps then share t s z path k (Some (fits t s ~at path z))
  else begin
    let below = Term.shift 1 (Term.combine Plus (Term.combine Minus z Path.low) Path.high) in
    let above = Term.shift (-1) (Term.combine Plus (Term.combine Minus z Path.high) Path.low) in
    let case path fact value = assume t s path [ fact ] (fun path -> share t s value path k None) in
    let under = case path (Term.shift 1 z, Path.low) below in
    let rest path =
      let over = case path (Term.shift 1 Path.high, z) above in
      pair over (case path (z, Path.high) z) in
    pair under (assume t s path [ Path.low, z ] rest)
  end

and compare_ t s op x y path k =
  let case bit facts = assume t s path facts (continue t s k (Bit bit)) in
  let next = Term.shift 1 in
  match op with
  | Less -> let yes = case true [ next x, y ] in pair yes (case false [ y, x ])
  | At_most -> let yes = case true [ x, y ] in pair yes (case false [ next y, x ])
  | Equal ->
    let same = case true [ x, y; y, x ] in
    let less = case false [ next x, y ] in
    Text.product [ same; less; case false [ next y, x ] ]

and divide t s ~at x y path k =
  let positive =
    at_most t s ~at path "a positive divisor (the current scope of /)" (Term.shift 1 Term.zero) y in
  let q = Term.atom (Text.app "Quotient.answer" [ Term.show x; Term.show y ]) in
  let between lo hi path =
    let within value = interval t s ~at path lo value hi "the range of a quotient" in
    let zero = within Term.zero in
    let all = within x in
    let proof = Text.app "Quotient.fits" (List.map Term.show [ lo; hi; x; y ] @ [ zero; all ]) in
    continue t s k (Int q) (Path.extend path (Path.within lo q hi proof)) in
  let known a b = Goal.prove s.goal path.order a b <> None in
  let rest =
    if known Term.zero x then between Term.zero x path
    else if known x Term.zero then between x Term.zero path
    else if k = Result && s.goal.range_only then between Path.low Path.high path
    else begin
      let yes = assume t s path [ Term.zero, x ] (between Term.zero x) in
      let no = assume t s path [ Term.shift 1 x, Term.zero ] (between x Term.zero) in
      Text.app "Machine.total" [ Term.origin; Term.show x; yes; no ]
    end in
  pair positive rest

and multiply t s ~at ~factor ~swapped x path k =
  let path = ref path and scopes = ref [] in
  let sum op a b =
    let z = Term.combine op a b in
    let value, next, scope = name_value t s z !path (Some (fits t s ~at !path z)) in
    path := next;
    scopes := scope :: !scopes;
    value in
  let y = Resolved.scale ~zero:Term.zero ~plus:(sum Plus) ~minus:(sum Minus) factor x in
  let exact = Product.proof (Term.show x) factor ~swapped in
  let proof = pair exact (continue t s k (Int y) !path) in
  List.fold_left (fun proof scope -> scope proof) proof !scopes

and read t s ~at buffer index path k =
  let prove = at_most t s ~at path "0 <= index < Iarray.length" in
  let above = prove Term.zero index in
  let inside = prove (Term.shift 1 index) (Path.length buffer) in
  let valid = fresh t in
  let observe seen = { Path.buffer; index; valid; seen } in
  let content entry path =
    let value = Path.content entry in
    if buffer.optional then Path.Optional value, path else Option.get value, path in
  let rest =
    if not buffer.optional then begin
      let entry = observe Certain in
      let value, path = content entry (Path.read path entry) in
      continue t s k value path
    end
    else begin
      let case entry equation =
        let value, path = content entry (Path.read path entry) in
        lambda equation
          (match Path.contradiction path with Some proof -> leaf t s proof | None -> continue t s k value path) in
      let payload = fresh t in
      let equation = fresh t in
      let missing = case (observe (Missing equation)) equation in
      let equation = fresh t in
      pair missing (lambda payload (case (observe (Present { equation; payload })) equation))
    end in
  pair (pair above inside) (lambda valid rest)

(* Prove the claims about one function. *)
let theorem t (definition : Resolved.definition) =
  let f = definition.func in
  let goal = Goal.make ?sums:(if definition.linear then Some t.copies else None) ~records:t.records t.target t.functions f in
  let case (patterns, arguments, order) =
    let s = { goal; arguments; body = definition.body.source } in
    let body path = enter t s definition arguments path Result in
    let path = Path.start order in
    let proof =
      match rule Requires f with
      | None -> body path
      | Some r ->
        let admitted ok path = choose t s ok path body (fun _ -> leaf t s "tt") in
        enter t s (List.assoc r.predicate t.functions) arguments path (Then admitted) in
    patterns, proof in
  match List.map case (Goal.cases goal) with
  | exception Certificate.Large n ->
    Issue.resource ~file:t.file f.span "this arithmetic proof needs %s copies of a bound, raise --cases" (Z.to_string n)
  | clauses ->
    if goal.range_only && rule Requires f = None && List.for_all (( = ) int) f.inputs then
      t.ranges <- (f.name, goal) :: t.ranges;
    Goal.theorem goal clauses
