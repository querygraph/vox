(* Find a proof about an expression by following every path through it.

   The search reads the same resolved program as the model. A continuation receives the value
   of an expression and what is known on the path. The kernels check every proof, so a mistake
   here can only lose one. *)
open Program

type t = {
  file : string;
  target : Target.t;
  layouts : Layouts.t;
  functions : (string * Resolved.definition) list;
  libraries : Resolved.library list;
  copies : int;
  mutable cases : int;  (* How many more paths may be followed. *)
  mutable names : int;
  mutable ranges : (string * Goal.t) list;  (* Theorems that a final call can reuse. *)
  mutable phase : Explain.phase option;  (* The part of a fold that is being proved. *)
}

(* The function that is being proved. *)
type subject = {
  goal : Goal.t;
  arguments : Path.value list;
  body : expr;
  accept : Path.value -> Path.t -> string;  (* Prove what is claimed about a result. *)
}

type environment = {
  locals : (int * Path.value) list;
  shared : (int * (Resolved.expr * environment)) list;
}

type continuation =
  | Result  (* The value is what the function returns. *)
  | Named of (Path.value -> Path.t -> string)  (* It gets a name, so later steps can share it. *)
  | Then of (Path.value -> Path.t -> string)

let make ?(libraries = []) ~file ~cases ~layouts target functions =
  { file; target; layouts; functions; libraries; copies = cases; cases; names = 0; ranges = []; phase = None }

let nothing = { locals = []; shared = [] }
let fresh t = t.names <- t.names + 1; Text.indexed "q" t.names
let pair a b = Text.product [ a; b ]
let lambda name body = Printf.sprintf "(λ %s. %s)" name body
let bind slot value env = match slot with None -> env | Some slot -> { env with locals = (slot, value) :: env.locals }

let parameters (f : func) = List.fold_left2 (fun env p v -> bind (Resolved.slot p) v env) nothing f.params

let integer : Path.value -> Term.t = function Int x -> x | _ -> invalid_arg "expected an integer"
let buffer : Path.value -> Path.buffer = function Buffer b -> b | _ -> invalid_arg "expected an array"

(* Each path is one line of the proof. *)
let leaf t s proof =
  if t.cases <= 0 then
    Issue.resource ~file:t.file s.goal.func.span "machine proof needs more execution paths, raise --cases";
  t.cases <- t.cases - 1;
  "\n    " ^ proof

let fail t s ?missing ~at path reason =
  Explain.failure ~file:t.file ~libraries:t.libraries ~layouts:t.layouts ~limit:t.copies ~phase:t.phase t.target t.functions s.goal s.arguments path missing ~at reason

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
  | Int _ | Made _ | Unknown _ | Buffer _ -> invalid_arg "expected a Boolean"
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

(* Follow an unknown value once for each constructor, unless it is known here. [follow] gets the
   constructor, its parts and an equation. *)
let distinguish t s ~ty ~text ~fits (path : Path.t) follow =
  match List.assoc_opt text path.tags with
  | Some (tag, parts, equation) -> follow (tag, parts, equation) path
  | None ->
    let constructors = Option.get (Layouts.choices t.layouts ty) in
    let tags = List.map fst constructors in
    let case (tag, types) =
      let names = List.map (fun _ -> fresh t) types in
      let equation = fresh t in
      let proofs =
        match fits, Layouts.validity t.layouts ty with
        | Some proof, Some condition ->
          let condition = Text.app condition [ Target.low; Target.high ] in
          Layouts.parts_fit t.layouts ty types (Text.app "Machine.carry" [ condition; equation; proof ])
        | _ -> List.map (fun _ -> None) types in
      let part (ty, name) fits = Path.known t.layouts ?fits ty name in
      let parts, facts = List.split (List.map2 part (List.combine types names) proofs) in
      let path = Path.mark path ~ty text tag parts equation ~tags in
      let path = match List.concat facts with [] -> path | facts -> Path.extend path facts in
      let proof = match Path.contradiction path with Some proof -> leaf t s proof | None -> follow (tag, parts, equation) path in
      lambda (String.concat " " (names @ [ equation ])) proof in
    Text.app (Eliminators.cases ty) (text :: List.map case constructors)

(* Leave out a name that nothing uses. *)
let define (x : Term.t) value body =
  if Text.contains x.base body then Printf.sprintf "(let %s = %s in %s)" x.base (Term.show value) body else body

(* Give the proof of a fact a name, so that later proofs don't copy it. *)
let remember (fact : Order.fact) name body =
  if not (Text.contains name body) then body
  else Text.app "Machine.remember" [ Term.show fact.left; Term.show fact.right; fact.proof; lambda name body ]

let learn t path (facts : Order.fact list) =
  let named = List.map (fun fact -> fact, fresh t) facts in
  Path.extend path (List.map (fun ((fact : Order.fact), proof) -> { fact with proof }) named),
  fun body -> List.fold_right (fun (fact, name) body -> remember fact name body) named body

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
        Text.app "Machine.remember" [ Term.show f.left; Term.show f.right; proof; lambda f.proof body ] in
  let scope body =
    let body = List.fold_right remember hints body in
    let body =
      match within with
      | None -> body
      | Some (h, proof) ->
        Text.app "Linear.within" [ Target.low; Target.high; Term.show x; proof; lambda h body ] in
    Printf.sprintf "(let %s = %s in %s)" (Term.show x) (Term.show z) body in
  x, Path.extend path (facts @ List.map (fun (f, _, _) -> f) hints @ spelled), scope

let requires library (callee : Resolved.definition) (guard : Resolved.definition) =
  let prefix = match library with Some (l : Resolved.library) -> l.library ^ "." | None -> "" in
  Printf.sprintf "%s%s requires %s" prefix callee.func.name guard.func.name

let rec continue s k value path =
  match k with
  | Result -> s.accept value path
  | Named follow | Then follow -> follow value path

and enter t s (callee : Resolved.definition) arguments path k =
  match callee.body with
  | Compute body -> eval t s body (parameters callee.func arguments) path k
  | _ -> invalid_arg "Prove.enter"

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
  let give value = continue s k value path in
  match e.node with
  | Var slot -> give (List.assoc slot env.locals)
  | Boolean b -> give (Bit b)
  | Limit step -> give (Int (if step = Down then Path.low else Path.high))
  | Integer n ->
    let value = Digits.literal n in
    if Z.gt (Z.abs n) Z.one then Goal.anchor s.goal value.base n;
    give (Int value)
  | Succeed e -> eval t s e env path k
  | Fail _ ->
    (* An exception is only wrong if the function promises something about every result. *)
    if s.goal.func.check <> None || List.exists (fun kind -> rule kind s.goal.func <> None) [ Ensures_each; Same_as ] then
      fail t s ~at:e.source path "a successful callback on this path";
    leaf t s "tt"
  | Unreachable { missing_option } ->
    fail t s ~at:e.source path (if missing_option then "a present value in Option.get" else "an unreachable branch")
  | Assert (test, body) ->
    let confirm ok path = truth t s ~at:e.source "a true assertion" ok path (fun proof -> pair proof (eval t s body env path k)) in
    eval t s test env path (Then confirm)
  | Bind (slot, value, body) ->
    eval t s value env path (Named (fun x path -> eval t s body (bind slot x env) path k))
  | Make (tag, parts) -> all t s parts env path (fun values path -> continue s k (Made (tag, values)) path)
  | Otherwise label ->
    let default, outer = List.assoc label env.shared in
    eval t s default outer path k
  (* The default runs with the variables of the match, but keeps what the tests found out. *)
  | Share { label; default; body } -> eval t s body { env with shared = (label, (default, env)) :: env.shared } path k
  | Switch { subject; arms } ->
    let arm tag values path =
      let _, slots, body = List.find (fun (other, _, _) -> other = tag) arms in
      eval t s body (List.fold_left2 (fun env slot v -> bind slot v env) env slots values) path k in
    let branch (value : Path.value) path =
      match value with
      | Made (tag, values) -> arm tag values path
      | Unknown { ty; text; fits } ->
        distinguish t s ~ty ~text ~fits path (fun (tag, values, equation) path ->
          Text.app (Eliminators.enter ty tag) [ equation; arm tag values path ])
      | _ -> invalid_arg "expected a value with a constructor" in
    eval t s subject env path (Then branch)
  | Choose (test, yes, no) ->
    let follow branch path = eval t s branch env path k in
    eval t s test env path (Then (fun bit path -> choose t s bit path (follow yes) (follow no)))
  | Is { tag; operand } ->
    let test (value : Path.value) path =
      match value with
      | Made (other, _) -> continue s k (Bit (other = tag)) path
      | Unknown { ty; text; fits } ->
        distinguish t s ~ty ~text ~fits path (fun _ -> continue s k (Opaque (Text.app (Eliminators.test ty tag) [ text ])))
      | _ -> invalid_arg "expected an enumeration" in
    eval t s operand env path (Then test)
  | Field { index; base; _ } ->
    let field (row : Path.value) path =
      match row with Made (_, values) -> continue s k (List.nth values index) path | _ -> invalid_arg "expected a record" in
    eval t s base env path (Then field)
  | Record { tag; base; fields } ->
    let build values path =
      let kept, values = match base, values with
        | Some _, Path.Made (_, kept) :: values -> kept, values
        | None, values -> [], values
        | _ -> invalid_arg "expected a record" in
      let rec fill i values fields =
        match fields, values with
        | [], _ -> []
        | None :: rest, _ -> List.nth kept i :: fill (i + 1) values rest
        | Some _ :: rest, v :: values -> v :: fill (i + 1) values rest
        | Some _ :: _, [] -> assert false in
      continue s k (Made (tag, fill 0 values fields)) path in
    all t s (Option.to_list base @ List.filter_map Fun.id fields) env path build
  | Scale { factor; swapped; operand } ->
    eval t s operand env path (Named (fun x path -> multiply t s ~at:e.source ~factor ~swapped (integer x) path k))
  | Step { step; wraps; operand } ->
    eval t s operand env path (Then (fun x path -> move t s ~at:e.source step ~wraps (integer x) path k))
  | Length a ->
    eval t s a env path (Then (fun a path -> continue s k (Int (Path.length (buffer a))) path))
  | Arithmetic { op; wraps; left; right } ->
    integers t s left right env path (fun x y path -> arithmetic t s ~at:e.source op ~wraps x y path k)
  | Divide { part; left; right } -> integers ~named:true t s left right env path (fun x y path -> divide t s ~at:e.source part x y path k)
  | Compare (op, a, b) -> integers t s a b env path (fun x y path -> compare_ t s op x y path k)
  | Read (a, i) ->
    let read values path =
      match values with [ a; i ] -> read t s ~at:e.source (buffer a) (integer i) path k | _ -> assert false in
    all t s [ a; i ] env path read
  | Call { callee; guard; args; library; types } ->
    all ~named:true t s args env path (fun args path -> call t s ~at:e.source ?library ~types callee guard args path k)

and integers ?named t s a b env path follow =
  let both values path = match values with [ x; y ] -> follow (integer x) (integer y) path | _ -> assert false in
  all ?named t s [ a; b ] env path both

and call t s ~at ?library ~types callee guard args path k =
  let name = callee.func.name in
  (* A library can have a private function with the same name. *)
  let own = match List.assoc_opt name t.functions with Some d -> d == callee | None -> false in
  let reused =
    match k, List.assoc_opt name t.ranges with
    | Result, Some theorem when s.goal.range_only && own ->
      (* Only charge for the proofs that are needed. *)
      (try Goal.at_integers theorem ~caller:s.goal (List.map integer args) path.order
       with Certificate.Large _ -> None)
    | _ -> None in
  let run path =
    match library with
    | Some l when Promise.promised l callee -> receive t s ~at l ~types callee guard args path k
    | _ -> enter t s callee args path k in
  match reused, guard with
  | Some proof, _ -> leaf t s proof
  | None, None -> run path
  | None, Some guard ->
    let requirement = requires library callee guard in
    let invoke ok path = truth t s ~at requirement ok path (fun proof -> pair proof (run path)) in
    enter t s guard args path (Then invoke)

(* Continue with the one result of a promised call, knowing only its rule. *)
and receive t s ~at library ~types callee guard args path k =
  let f = callee.func and promise = Promise.of_library library callee in
  let text : Path.value -> string = function
    | Int x -> Term.show x
    | Bit b -> string_of_bool b
    | Opaque name | Unknown { text = name; _ } | Made (name, []) -> name
    | Buffer b -> b.name
    | Made _ -> invalid_arg "Prove.receive" in
  let key = { Path.promise; types; arguments = List.map text args } in
  match Path.answer path key with
  | Some (answer, value) -> Printf.sprintf "(%s.1.1.1 _ %s)" answer (continue s k value path)
  | None ->
    let accepted =
      match guard with
      | None -> "refl"
      | Some guard ->
        let holds ok path = truth t s ~at (requires (Some library) callee guard) ok path (leaf t s) in
        enter t s guard args path (Then holds) in
    let premises = discharge s (Goal.contract library f.name) ~text args path in
    let kept = String.concat " " ((Promise.proof promise :: List.map Spelling.ty types) @ premises @ [ accepted ]) in
    let answer = fresh t in
    let x = fresh t in
    let value, facts =
      match f.output with
      (* The rule holds for every type, so it can't say that an integer is in range. *)
      | Param i -> Path.known t.layouts (List.nth types i) x
      | ty -> Path.known t.layouts ~fits:(answer ^ ".1.0") ty x in
    let path = if facts = [] then path else Path.extend path facts in
    let path = Path.remember path key (answer, value) in
    let follow ok path = choose t s ok path (continue s k value) (fun _ -> leaf t s "tt") in
    let rule = List.assoc (Option.get (rule Ensures f)).predicate library.definitions in
    let rest = enter t s rule (args @ [ value ]) path (Then follow) in
    Printf.sprintf "(let %s = %s in (let %s = %s.0 in (%s.1.1.1 _ (%s.1.1.0 _ %s))))" answer kept x answer answer answer rest

(* Give a rule the actual inputs, and a proof of each premise about them. *)
and discharge s (contract : Goal.t) ~text args (path : Path.t) =
  let same = List.map (fun x -> x, Term.atom x) [ Target.low; Target.high; Target.cap; Path.byte.base; Term.origin ] in
  let formal = List.combine (List.combine contract.arguments contract.inputs) args in
  let lengths ((_, input), arg) : (string * Term.t) list =
    match (input : Path.value), (arg : Path.value) with
    | Buffer a, Buffer b -> [ (Path.length a).base, Path.length b ]
    | Int a, Int b -> [ a.base, b ]
    | _ -> [] in
  let cells ((_, input), arg) =
    match (input : Path.value), (arg : Path.value) with
    | Buffer { cells = Some a; _ }, Buffer { cells = Some b; _ } -> [ a, b ]
    | _ -> [] in
  let terms = List.concat_map lengths formal @ same in
  let actual (x : Term.t) = Term.shift (Term.offset x) (List.assoc x.base terms) in
  let bound (f : Order.fact) =
    match Goal.prove s.goal path.order (actual f.left) (actual f.right) with
    | Some proof -> f.proof, proof
    | None -> failwith "a checked argument must satisfy the library's bounds" in
  let bounds = List.map bound contract.facts in
  let limits = List.map (fun (name, proof) -> proof, Goal.limit s.goal name) contract.limits in
  let known = limits @ bounds @ List.concat_map cells formal @ List.map (fun ((name, _), arg) -> name, text arg) formal in
  List.filteri (fun i _ -> i >= contract.assumed) contract.binders
  |> List.map (fun name -> Option.value (List.assoc_opt name known) ~default:name)
(* Name a sum once, so that later operations don't copy its spelling. *)
and share t s z path k checked =
  match k, checked with
  | Result, Some proof when s.goal.range_only -> leaf t s (Text.app "Linear.final" [ proof ])
  | Named follow, _ ->
    let x, path, scope = name_value t s z path checked in
    scope (follow (Int x) path)
  | _ ->
    let rest = continue s k (Int z) path in
    match checked with
    | Some proof when not (s.goal.range_only && k = Result) -> pair proof rest
    | _ -> rest

and move t s ~at step ~wraps x path k =
  let value amount = Term.shift amount x in
  let case facts value = assume t s path facts (continue s k (Int value)) in
  match step, wraps with
  | _, false ->
    let next = value (if step = Up then 1 else -1) in
    let proof = fits t s ~at path next in
    if next.parts <> None then share t s next path k (Some proof) else pair proof (continue s k (Int next) path)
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
  let case bit facts = assume t s path facts (continue s k (Bit bit)) in
  let next = Term.shift 1 in
  match op with
  | Less -> let yes = case true [ next x, y ] in pair yes (case false [ y, x ])
  | At_most -> let yes = case true [ x, y ] in pair yes (case false [ next y, x ])
  | Equal ->
    let same = case true [ x, y; y, x ] in
    let less = case false [ next x, y ] in
    Text.product [ same; less; case false [ next y, x ] ]

(* The quotient [q] and the remainder [r] of [x] lie between zero and [x], and [r] is smaller
   than [y]. If [y] is a constant, also [q * y + r = x]. *)
and divide t s ~at part x y path k =
  let unit_ = Term.shift 1 Term.zero in
  let positive = at_most t s ~at path "a positive divisor" unit_ y in
  let rule name arguments = Text.app ("Quotient." ^ name) (List.map Term.show arguments) in
  let between lo hi path name value =
    let within x = interval t s ~at path lo x hi "the range of a quotient" in
    let zero = within Term.zero in
    let all = within x in
    Path.within lo value hi (Text.app (rule name [ lo; hi; x; y ]) [ zero; all ]) in
  let choose q r = Path.Int (if part = Quotient then q else r) in
  let answer = Term.atom (rule "answer" [ x; y ]) and rest = Term.atom (rule "rest" [ x; y ]) in
  (* On either side of zero the remainder has another bound. *)
  let side ~above path =
    let q = Term.atom (fresh t) and r = Term.atom (fresh t) in
    let lo, hi = if above then Term.zero, x else x, Term.zero in
    let sign = Option.get (Goal.prove s.goal path.Path.order lo hi) in
    let small : Order.fact =
      let bound name = Text.app (rule name [ x; y ]) [ sign; positive ] in
      if above then { left = Term.shift 1 r; right = y; proof = bound "under" }
      else { left = Term.shift 1 (Term.combine Minus Term.zero y); right = r; proof = bound "over" } in
    let path, scope = learn t path (small :: between lo hi path "fits" q @ between lo hi path "left" r) in
    let path = { path with quotients = ((Term.show x, Term.show y), (q, r)) :: path.quotients } in
    let finish path = continue s k (choose q r) path in
    let factor = if Term.equal y unit_ then Some Z.one else if y.steps = "" then List.assoc_opt y.base s.goal.anchors else None in
    let body =
      match factor with
      | None -> finish path
      | Some factor -> whole t s ~above ~positive x y q r factor path finish in
    define q answer (define r rest (scope body)) in
  let known a b = Goal.prove s.goal path.order a b <> None in
  let proof =
    match Path.quotient path x y with
    | Some (q, r) -> continue s k (choose q r) path
    | None ->
      if known Term.zero x then side ~above:true path
      else if known x Term.zero then side ~above:false path
      else if k = Result && s.goal.range_only then
        let value, name = if part = Quotient then answer, "fits" else rest, "left" in
        continue s k (Int value) (Path.extend path (between Path.low Path.high path name value))
      else begin
        let yes = assume t s path [ Term.zero, x ] (side ~above:true) in
        let no = assume t s path [ Term.shift 1 x, Term.zero ] (side ~above:false) in
        Text.app "Machine.total" [ Term.origin; Term.show x; yes; no ]
      end in
  pair positive proof

(* Name the multiples of [q] on the way to [q * factor]. They go from zero towards [x], and never
   pass it. A later multiplication finds them there. *)
and whole t s ~above ~positive x y q r factor path follow =
  let sign (z : Term.t) proof : Order.fact =
    let left, right = if above then Term.zero, z else z, Term.zero in
    { left; right; proof } in
  let known z = sign z (Option.get (Goal.prove s.goal path.Path.order (sign z "").left (sign z "").right)) in
  let facts = ref [] and scopes = ref [] and products = ref [] in
  let note (fact : Order.fact) =
    let named = { fact with proof = fresh t } in
    facts := named :: !facts;
    scopes := remember fact named.proof :: !scopes;
    named in
  let side n (z, (away : Order.fact)) (a, (from : Order.fact)) =
    let sum = Term.atom (fresh t) in
    let plus = Term.combine Plus z a and same = Text.app "Machine.same" [ Term.show sum ] in
    scopes := define sum plus :: !scopes;
    (* The sum is further from zero than [z]. *)
    let grows = note (
      if above then { left = z; right = sum; proof = Text.app "Quotient.more" [ Term.show z; from.proof ] }
      else { left = sum; right = z; proof = Text.app "Quotient.less" [ Term.show z; from.proof ] }) in
    let steps = if above then [ away.proof; grows.proof ] else [ grows.proof; away.proof ] in
    let beyond = note (sign sum (Option.get (Order.compose steps))) in
    facts := { left = plus; right = sum; proof = same } :: { left = sum; right = plus; proof = same } :: !facts;
    products := ((Term.show q, Z.to_string n), sum) :: !products;
    sum, beyond in
  let multiple = Resolved.multiple ~known:(fun _ -> None) ~plus:side factor (q, known q) in
  let total, _ = side Z.zero multiple (r, known r) in
  let equal =
    let exact = Product.proof (Term.show q) factor ~swapped:false in
    Text.app "Quotient.split" (List.map Term.show [ x; y; fst multiple ] @ [ positive; exact ]) in
  ignore (note { left = total; right = x; proof = Text.app "Machine.via" [ equal ] });
  ignore (note { left = x; right = total; proof = Text.app "Machine.reverse" [ equal ] });
  let body = follow (Path.extend { path with products = !products @ path.products } (List.rev !facts)) in
  List.fold_left (fun body scope -> scope body) body !scopes

and multiply t s ~at ~factor ~swapped x path k =
  let path = ref path and scopes = ref [] in
  let sum op a b =
    let z = Term.combine op a b in
    let value, next, scope = name_value t s z !path (Some (fits t s ~at !path z)) in
    path := next;
    scopes := scope :: !scopes;
    value in
  let known n =
    let reuse z =
      let proof = fits t s ~at !path z in
      let scope body = Text.app "Linear.within" [ Target.low; Target.high; Term.show z; proof; lambda "_" body ] in
      scopes := scope :: !scopes;
      z in
    Option.map reuse (Path.product !path x n) in
  let y =
    if Z.sign factor = 0 then Term.zero
    else if Z.sign factor > 0 then Resolved.multiple ~known ~plus:(fun _ -> sum Plus) factor x
    else Resolved.multiple ~known:(fun _ -> None) ~plus:(fun _ -> sum Plus) (Z.neg factor) (sum Minus Term.zero x) in
  let proof = pair (Product.proof (Term.show x) factor ~swapped) (continue s k (Int y) !path) in
  List.fold_left (fun proof scope -> scope proof) proof !scopes

and read t s ~at buffer index path k =
  let prove = at_most t s ~at path (if buffer.element = char then "0 <= index < String.length" else "0 <= index < Iarray.length") in
  let above = prove Term.zero index in
  let inside = prove (Term.shift 1 index) (Path.length buffer) in
  let valid = fresh t in
  let proof = Option.map (fun cells -> Text.app cells [ Term.show index; valid ]) buffer.cells in
  let give path ?fits ty text seen follow =
    let value, facts = Path.known t.layouts ?fits ty text in
    let parts = Path.scalars t.layouts ty value in
    follow value (Path.read path { buffer; index; valid; seen; content = Some value; parts } facts) in
  let rest =
    match buffer.element with
    | Data ("option", [ item ]) ->
      let settle path follow = match Path.contradiction path with Some proof -> leaf t s proof | None -> follow path in
      let payload = fresh t in
      let equation = fresh t in
      let missing =
        let path = Path.read path { buffer; index; valid; seen = Missing equation; content = None; parts = [] } [] in
        lambda equation (settle path (continue s k (Made ("None", [])))) in
      let equation = fresh t in
      let fits proof =
        if item = int then Text.app "Choice.bounded" [ proof; equation ]
        else
          let condition = Text.app (Option.get (Layouts.validity t.layouts buffer.element)) [ Target.low; Target.high ] in
          Text.app "Machine.carry" [ condition; equation; proof ] in
      let present =
        give path ?fits:(Option.map fits proof) item payload (Present { equation; payload }) (fun value path ->
          settle path (continue s k (Made ("Some", [ value ])))) in
      pair missing (lambda payload (lambda equation present))
    | ty -> give path ?fits:proof ty (Printf.sprintf "(%s.1 %s %s)" buffer.name (Term.show index) valid) Certain (continue s k) in
  pair (pair above inside) (lambda valid rest)
