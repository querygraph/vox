(* Find a proof about an expression by following every path through it.

   The search reads the same resolved program as the model. A continuation receives the value
   of an expression and what is known on the path. The kernels check every proof, so a mistake
   here can only lose one. *)
open Program

(* What a property may use itself for. *)
type induction =
  | Parts of int list  (* Parts of the arguments at these places. *)
  | Smaller  (* Any arguments that make the function it is about end sooner. *)

(* May a proof read the definition of a function that counts its steps? Only for a call with the
   arguments of the property itself, because the proof wouldn't end otherwise. *)
type opens =
  | Nothing
  | Instead  (* The call itself is forgotten. *)
  | Both  (* It is also known as a call, so that a property can say something about it. *)

type t = {
  file : string;
  target : Target.t;
  layouts : Layouts.t;
  authored : Authored.t;  (* The program to show examples for. *)
  functions : (string * Resolved.definition) list;
  libraries : Resolved.library list;
  copies : int;
  mutable quiet : bool;  (* Only say where a proof stops, without looking for an example. *)
  mutable patient : bool;  (* Go on after something without a proof, to see what else has none. *)
  mutable wrong : span list;  (* What had no proof where the search went on: guesses, and all else if it is patient. *)
  mutable cases : int;  (* How many more paths may be followed. *)
  mutable names : int;
  mutable ranges : (string * Goal.t) list;  (* Theorems that a final call can reuse. *)
  mutable step : (string * Goal.t) list;  (* What the functions that are being proved may assume about each other's calls. *)
  mutable proved : (string * Goal.t) list;  (* The functions with a proof that a call can use. *)
  mutable closed : string list;
      (* Functions that don't call themselves, but whose definitions this proof doesn't read either. It only uses
         what was proved about them. *)
  mutable folded : string list;  (* Those that some proof used in this way. AnTT may not unfold them by itself. *)
  closing : bool;  (* May a proof do that? Not if another module or a proof by the author looks inside. *)
  mutable lemmas : (Resolved.definition * Goal.t) list;  (* The properties with a proof. *)
  mutable induction : (Resolved.definition * induction * Goal.t) option;  (* The property that is being proved by induction. *)
  mutable using : Resolved.definition option;  (* The property whose definition is being read for a proof. *)
  mutable counted : (string * (Ending.t * Goal.t)) list;
      (* Why each function that counts its steps ends, and its theorem for any number of steps. *)
  mutable opens : opens;
  mutable opened : Resolved.definition list;  (* Those that some proof reads. They need [Grown]. *)
  mutable compared : (string * Resolved.definition option) list;
      (* The functions behind [=] that a proof asked for, if they have the theorems of [Exact]. *)
  mutable looser : string list;  (* Proofs that a value fits, for a function that asks less than the caller knows. *)
  mutable taken : Exact.taken list;  (* The parts of equal values that some proof compares. *)
  mutable exact : Resolved.definition list;  (* The functions behind [=] whose answers some proof uses as equations. *)
  mutable phase : Explain.phase option;  (* The part of a fold that is being proved. *)
  help : helper;  (* [truth] with the help of the properties. *)
}

(* Show that a test succeeds here, or that this path is impossible. Then go on with the proof. *)
and helper = t -> subject -> at:expr -> string -> Path.value -> Path.t -> (string -> string) -> string

(* The function that is being proved. *)
and subject = {
  goal : Goal.t;
  arguments : Path.value list;
  body : expr;
  accept : Path.value -> Path.t -> string;  (* Prove what is claimed about a result. *)
}

type environment = {
  locals : (int * Path.value) list;
  shared : (int * (Resolved.expr * environment)) list;
  within : (Resolved.definition * ty list) option;
      (* The recursive function whose definition this is, if it isn't the one that is being proved. *)
  outer : Path.value list option;  (* Its arguments, if it counts its steps. *)
}

type continuation =
  | Result  (* The value is what the function returns. *)
  | Named of (Path.value -> Path.t -> string)  (* It gets a name, so later steps can share it. *)
  | Then of (Path.value -> Path.t -> string)

(* What a call may use about a function without looking at its definition. *)
type contract = {
  promise : Promise.t;
  instance : ty list;  (* Its type arguments. *)
  contract : Goal.t;
  kept : string list -> string -> string;  (* The evidence, from the premises and the precondition. *)
  requirement : string option;
  guard : Resolved.definition option;
  rule : Resolved.definition option;
}

let make ?(libraries = []) ?(closing = false) ~help ~file ?(quiet = false) ?authored ~cases ~layouts target functions =
  { help; file; target; layouts; functions; authored = Option.value authored ~default:(Authored.same ~layouts functions); libraries; quiet; patient = false; wrong = []; copies = cases; cases; names = 0; ranges = []; step = []; proved = []; closed = []; folded = []; closing; lemmas = []; induction = None; using = None; counted = []; opens = Nothing; opened = []; compared = []; exact = []; looser = []; taken = []; phase = None }

let nothing = { locals = []; shared = []; within = None; outer = None }

(* Is this the definition of another function? One that counts its steps is only read once, so
   there it is safe to use what the constructor of an argument says about earlier answers. *)
let inside env = env.within <> None && env.outer = None
(* Is a call of this function only known by what was proved about it? *)
let opaque t (callee : Resolved.definition) = callee.func.recursive || List.mem callee.func.name t.closed
let fresh t = t.names <- t.names + 1; Text.indexed "q" t.names
let pair a b = Text.product [ a; b ]
let lambda = Scope.lambda
let scope t (s : subject) path = Scope.start s.goal (fun () -> fresh t) path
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

exception Unproved of span

(* This only returns if the search is patient. *)
let fail t s ?missing ~at path reason =
  if t.patient then (t.wrong <- Explain.place at :: t.wrong; "")
  else if t.quiet then raise (Unproved (Explain.place at))
  else Explain.failure ~file:t.file ~libraries:t.libraries ~layouts:t.layouts ~authored:t.authored ~limit:t.copies ~phase:t.phase t.target t.functions s.goal s.arguments path missing ~at reason

(* The rule that every character is a byte, and a byte for a position outside of a string. *)
let bytes = [ Text.app "Characters.Fits" [ Term.origin; Term.origin ]; Digits.byte 0 ]

(* How the definition of a string spells its length, and that this is the length that Vox knows. *)
let own_length (s : Path.buffer) = Term.atom (s.name ^ ".0")

let own_size (s : Path.buffer) : Order.fact list =
  match s.size with
  | None -> []
  | Some size ->
    let proof = Text.app "Machine.same" [ Term.show size ] in
    [ { left = own_length s; right = size; proof }; { left = size; right = own_length s; proof } ]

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

(* A proof that every integer in a value fits. The declaration of a type decides which parts of a
   value need one. [field] is the declared type of the part, with the parameters of the type
   around it. A part that is one of these parameters needs a proof only if it has integers. *)
let fitting t s ~at ty value path =
  let rec fit field ty (value : Path.value) =
    let bounded = Layouts.condition t.layouts ty <> None in
    match field, value with
    | Param _, _ when not bounded -> "tt"
    | _, Int x when ty = char -> interval t s ~at path Term.zero x Path.byte "a character's code"
    | _, Int x when ty = int -> fits t s ~at path x
    | _, Unknown { fits = Some proof; _ } when bounded -> proof
    | _, Buffer b ->
      let size = interval t s ~at path Term.zero (Path.length b) Path.high "the length of an array" in
      pair size (Option.value b.cells ~default:"(λ _ _. tt)")
    | _, Made (tag, values) ->
      let types = List.assoc tag (Option.get (Layouts.constructors t.layouts ty)) in
      let fields = Layouts.declared t.layouts (match field with Param _ -> None | _ -> Some field) ty tag in
      let covered = List.filter (fun (field, _, _) -> Layouts.covered t.layouts field) (List.map2 (fun f (t, v) -> f, t, v) fields (List.combine types values)) in
      (match List.map (fun (field, ty, value) -> fit field ty value) covered with
       | [] -> "tt"
       | [ proof ] -> proof
       | proofs -> Text.product proofs)
    | _, Unknown { text; _ } -> Text.app (Layouts.always field) [ Target.low; Target.high; text ]
    | _ -> "tt" in
  fit (Param 0) ty value

(* How a value is spelled as an argument. One that was only taken apart keeps its name. A [plain]
   spelling shows AnTT the constructors, so that it sees which part of an argument this is. *)
let rec spell ?(plain = false) t ty : Path.value -> string = function
  | Int x -> Term.show x
  | Bit b -> string_of_bool b
  | Opaque name | Unknown { text = name; _ } -> name
  | Buffer b -> b.name
  | Made ("None", []) -> Text.app "Choice.absent" (match ty with Data (_, types) -> List.map Spelling.ty types | _ -> [])
  | Made (tag, parts) ->
    let types = List.assoc tag (Option.get (Layouts.constructors t.layouts ty)) in
    let parts = List.map2 (fun ty part -> spell ~plain t ty part) types parts in
    let whole i part = Text.inside ("(" ^ Layouts.projection ty i ^ " ") ")" part in
    let whole_type = Layouts.fields t.layouts ty <> None in
    match if not whole_type then [] else List.sort_uniq compare (List.mapi whole parts) with
    | [ Some name ] -> name
    | _ -> if tag = "Some" then Text.app "some₀" parts else if plain && not whole_type then Eliminators.construct tag parts else Model.built ty tag parts

(* The calls of a recursive function to itself may never end. *)
exception Unbounded of expr

(* Show that a test succeeds here, or that this path is impossible. [missing] goes on without a proof. *)
let truth t s ?missing ~at reason (value : Path.value) (path : Path.t) accept =
  let otherwise () =
    match Order.contradiction (Goal.refine s.goal path.order None) with
    | Some proof -> leaf t s proof
    | None -> match missing with Some follow -> follow () | None -> accept (fail t s ~at path reason) in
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

let choose ?(by = "Machine.split") t s (value : Path.value) path yes no =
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
    Text.app by [ name; yes; no ]

(* No depth is negative. *)

(* Follow an unknown value once for each constructor, unless it is known here. [follow] gets the
   constructor, its parts and an equation. *)
let distinguish t s ~ty ~text ~fits (path : Path.t) follow =
  match List.assoc_opt text path.tags with
  | Some (tag, parts, equation) -> follow (tag, parts, equation) path
  | None ->
    let constructors = Option.get (Layouts.choices t.layouts ty) in
    let deep r = List.exists (Resolved.exists (fun e -> match e.node with Depth _ -> true | _ -> false)) (Resolved.parts (List.assoc r.predicate t.functions).body) in
    let measured = match rule Ensures s.goal.func with Some r -> deep r | None -> false in
    let tags = List.map fst constructors in
    let case (tag, types) =
      let names = List.map (fun _ -> fresh t) types in
      let equation = fresh t in
      let proofs =
        match fits, Layouts.validity t.layouts ty with
        | Some proof, Some condition ->
          let condition = Text.app condition [ Target.low; Target.high ] in
          Layouts.parts_fit t.layouts ty tag (Text.app "Machine.carry" [ condition; equation; proof ])
        | _ -> List.map (fun _ -> None) types in
      let part (ty, name) fits = Path.known t.layouts ?fits ty name in
      let parts, facts = List.split (List.map2 part (List.combine types names) proofs) in
      let path = Path.mark path ~ty text tag parts equation ~tags in
      let depth ty x = Option.map (fun d -> Term.atom (Text.app "pos₀" [ d ]), d) (Model.depth t.layouts ty x) in
      (* In a recursive function, a part that can contain such a value is a step closer to the end.
         A rule about the length of a list needs to know that too. *)
      let closer i (ty', x) : Order.fact list =
        if not ((List.exists (fun (_, (goal : Goal.t)) -> goal.steps <> None) t.step || measured || t.opens <> Nothing) && Layouts.returns t.layouts ~whole:ty ty') then []
        else
          match depth ty' x, depth ty text with
          | Some (part, name), Some (whole, _) ->
            [ { left = Term.shift 1 part; right = whole; proof = Text.app (Eliminators.closer tag i) [ equation ] }; Ending.natural name ]
          | _ -> [] in
      let closer = List.concat (List.mapi closer (List.combine types names)) in
      let path = match List.concat facts @ closer with [] -> path | facts -> Path.extend path facts in
      let proof = match Path.contradiction path with Some proof -> leaf t s proof | None -> follow (tag, parts, equation) path in
      lambda (String.concat " " (names @ [ equation ])) proof in
    Text.app (Eliminators.cases ty) (text :: List.map case constructors)

let requires library (callee : func) (guard : Resolved.definition) =
  if guard.func.inside <> None then
    if Explain.is_loop callee then "a true invariant before each round" else "the right arguments for " ^ Explain.mention callee
  else
  let prefix = match library with Some (l : Resolved.library) -> l.library ^ "." | None -> "" in
  Printf.sprintf "%s%s requires %s" prefix callee.name guard.func.name

let rec continue s k value path =
  match k with
  | Result -> s.accept value path
  | Named follow | Then follow -> follow value path

(* [inside] says that this belongs to a definition that is being followed, as for the rule of a call
   there. See [learn]. *)
and enter ?types ?(inside = false) t s (callee : Resolved.definition) arguments path k =
  match callee.body with
  | Compute _ when callee.func.recursive ->
    let types = Option.value types ~default:(List.init callee.func.arity (fun i -> Param i)) in
    rely ~inside t s ~at:s.body ~types callee None arguments path k
  | Compute body ->
    let body = Option.fold ~none:body ~some:(fun types -> Resolved.instantiate types body) types in
    let within = if inside then Some (callee, Option.value types ~default:[]) else None in
    eval t s body { (parameters callee.func arguments) with within } path k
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
    give (Int (Goal.literal s.goal n))
  | Text text ->
    let size = Goal.literal s.goal (Z.of_int (String.length text)) in
    give (Buffer { name = Characters.spelled text; cells = Some (Characters.proof text); element = char; size = Some size; made = Constant text })
  | Succeed e -> eval t s e env path k
  | Fail _ ->
    (* An exception is only wrong if the function promises something about every result. *)
    if s.goal.func.check <> None || List.exists (fun kind -> rule kind s.goal.func <> None) [ Ensures_each; Same_as ] then
      ignore (fail t s ~at:e.source path "a successful callback on this path");
    leaf t s "tt"
  | Unreachable wanted -> t.help t s ~at:e.source wanted (Bit false) path Fun.id
  | Assert (test, body) ->
    let confirm ok path =
      let go path = eval t s body env path k in
      let follow proof = pair proof (go path) in
      let missing = match e.source.term with
        (* Note a wrong guess, and see what else is wrong where it holds. Otherwise the next call
           would miss it too, and end the search. *)
        | Program.Assert { check; _ } when t.quiet && Program.guessed check ->
          Some (fun () ->
            t.wrong <- check :: t.wrong;
            match ok with Path.Opaque name -> go (Path.record path name true "") | _ -> "")
        | _ -> None in
      let wanted = match e.source.term, test.node with
        | Program.Assert { callee = Some callee; _ }, Call { callee = rule; _ } -> Printf.sprintf "%s requires %s" callee rule.func.name
        | _ -> "a true assertion" in
      if Option.is_none missing then t.help t s ~at:e.source wanted ok path follow
      else truth t s ?missing ~at:e.source wanted ok path follow in
    eval t s test env path (Then confirm)
  | Bind (slot, value, body) ->
    eval t s value env path (Named (fun x path -> eval t s body (bind slot x env) path k))
  | Make (tag, parts) -> all t s parts env path (fun values path -> continue s k (Made (tag, values)) path)
  (* The same arguments give the same result, since a function that is an argument has to be pure. *)
  | Apply (f, args) ->
    all t s (f :: args) env path (fun values path ->
      match values with
      | Opaque name :: values ->
        let text = Text.app name (List.map2 (spell t) (List.map Resolved.ty args) values) in
        continue s k (fst (Path.known t.layouts (Resolved.ty e) text)) path
      | _ -> invalid_arg "expected a function")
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
        apart t s ~inside:(inside env) ~ty ~text ~fits path (fun (tag, values, equation) path ->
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
        apart t s ~inside:(inside env) ~ty ~text ~fits path (fun _ -> continue s k (Opaque (Text.app (Eliminators.test ty tag) [ text ])))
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
  | Slice (a, from, size) ->
    let slice values path =
      match values with
      | [ a; from; size ] ->
        let a = buffer a and from = integer from and size = integer size in
        let arguments = [ a.name; Term.show from; Term.show size ] in
        let cells = Option.map (fun known -> Text.app "Pieces.part" (bytes @ arguments @ [ known ])) a.cells in
        continue s k (Buffer { name = Text.app "Pieces.slice" arguments; cells; element = char; size = Some size; made = Part (a, from) }) path
      | _ -> assert false in
    all ~named:true t s [ a; from; size ] env path slice
  | Join (size, a, b) ->
    let join values path =
      match values with
      | [ size; a; b ] ->
        let size = integer size and a = buffer a and b = buffer b in
        let arguments = [ Term.show size; a.name; b.name ] in
        let cells = match a.cells, b.cells with
          | Some first, Some second -> Some (Text.app "Pieces.holds" (bytes @ arguments @ [ first; second ]))
          | _ -> None in
        continue s k (Buffer { name = Text.app "Pieces.join" arguments; cells; element = char; size = Some size; made = Joined (a, b) }) path
      | _ -> assert false in
    all ~named:true t s [ size; a; b ] env path join
  | Depth a ->
    let rec depth : Path.value -> Term.t * Order.fact list = function
      | Made ("::", [ _; rest ]) -> let n, facts = depth rest in Term.shift 1 n, facts
      | Made (_, _) -> Term.zero, []
      | value ->
        let name = Option.get (Model.depth t.layouts (Resolved.ty a) (spell t (Resolved.ty a) value)) in
        Term.atom (Text.app "pos₀" [ name ]), [ Ending.natural name ] in
    eval t s a env path (Then (fun a path ->
      let n, facts = depth a in
      continue s k (Int n) (if facts = [] then path else Path.extend path facts)))
  | Arithmetic { op; wraps; left; right } ->
    integers t s left right env path (fun x y path -> arithmetic t s ~at:e.source op ~wraps x y path k)
  | Multiply (a, b) -> integers ~named:true t s a b env path (fun x y path -> times t s ~at:e.source x y path k)
  | Divide { part; left; right } -> integers ~named:true t s left right env path (fun x y path -> divide t s ~at:e.source part x y path k)
  | Compare (op, a, b) -> integers t s a b env path (fun x y path -> compare_ t s op x y path k)
  | Read (a, i) ->
    let read values path =
      match values with [ a; i ] -> read t s ~at:e.source (buffer a) (integer i) path k | _ -> assert false in
    all t s [ a; i ] env path read
  | Call { callee; guard; args; library; types } ->
    all ~named:true t s args env path (fun args path -> call t s ~at:e.source ?library ~types callee guard args path k)

  | Again { callee; guard; args } ->
    let call args path =
      match env.within with
      | None -> again t s ~at:e.source callee guard args path k
      | Some (_, types) ->
        let callee = List.assoc callee t.functions in
        admitted t s ~at:e.source ~types callee.func guard args path (fun path ->
          match env.outer with
          | None -> rely ~inside:true t s ~at:e.source ~types callee guard args path k
          | Some outer -> steadily t s ~at:e.source ~types callee guard ~outer args path (finished t s ~at:e.source ~types callee guard args path k)) in
    all ~named:true t s args env path call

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
    | Some l when callee.func.recursive ->
      Issue.unsupported ~file:t.file at.span "say what %s.%s returns with [@@vox.ensures], because it calls itself" l.library name
    | None when callee.func.recursive -> rely t s ~at ~types callee guard args path k
    | None when opaque t callee ->
      if not (List.mem name t.folded) then t.folded <- name :: t.folded;
      finished t s ~at ~types callee guard args path k
    | None when makes callee.func -> gather t s ~types callee args path k
    | _ -> enter t s ~types callee args path k in
  match reused, guard with
  | Some proof, _ -> leaf t s proof
  | None, _ -> admitted t s ~at ?library ~types callee.func guard args path run

(* First show that a call satisfies the precondition. *)
and admitted t s ~at ?library ~types f guard args path run =
  match guard with
  | None -> run path
  | Some guard ->
    let invoke ok path = t.help t s ~at (requires library f guard) ok path (fun proof -> pair proof (run path)) in
    enter t s guard ~types:(tested guard types f []) args path (Then invoke)

(* The array or the string that a loop makes. Every element has to be safe first. A second call with
   the same arguments makes the same one. *)
and gather t s ~types (callee : Resolved.definition) args path k =
  let f = callee.func in
  let texts = List.map2 (spell t) (List.map (Instance.apply types) f.inputs) args in
  let key = { Path.promise = { unit_name = ""; promised = f.name; needs = [] }; types; arguments = texts } in
  match Path.answer path key with
  | Some { given; value; _ } -> Printf.sprintf "(%s.1.1.1 _ %s)" given (continue s k value path)
  | None ->
    let array, _ = looped callee args and element = Fragment.element (Instance.apply types f.output) in
    let i = fresh t and live = fresh t in
    let place = Term.atom i in
    let safe =
      let path = Path.extend path (Path.inside place array live) in
      match Path.contradiction path with
      | Some proof -> leaf t s proof
      | None -> compute t s ~types callee args place path (fun value path -> leaf t s (fitting t s ~at:s.body element value path)) in
    let fits = match Layouts.validity t.layouts element with
      | Some condition -> Text.app condition [ Target.low; Target.high ]
      | None -> "(λ _. Unit {0})" in
    let plan = Text.app (Spelling.instance f.name (List.map Spelling.ty types)) (Promise.values callee.given @ (Target.low :: Target.high :: texts)) in
    let given = fresh t and name = fresh t in
    let value = Path.Buffer
        { name; element; size = None; made = Looped { loop = f.name; types; inputs = args; given };
          cells = Option.map (fun _ -> given ^ ".1.0") (Layouts.validity t.layouts element) } in
    let path = Path.extend path (Scope.equal (Path.length (buffer value)) (Path.length array) (given ^ ".1.1.0.0")) in
    let path = Path.remember path key { given; value; inputs = args; origin = path.origin } in
    Printf.sprintf "(let %s = %s in (let %s = %s.0 in (%s.1.1.1 _ %s)))" given
      (Text.app "Direct.made" [ plan; fits; lambda (i ^ " " ^ live) safe ]) name given given (continue s k value path)

(* The array that a loop goes over, and the names that its body has for the arguments. *)
and looped (callee : Resolved.definition) args =
  match callee.body with
  | Each { array; _ } -> let env = parameters callee.func args in buffer (List.assoc array env.locals), env
  | _ -> invalid_arg "Prove.looped"

(* What the body of a loop computes at this position. *)
and compute t s ~types (callee : Resolved.definition) args place path follow =
  match callee.body with
  | Each { index; item; _ } ->
    let _, env = looped callee args in
    eval t s (Resolved.instantiate types item) (bind index (Path.Int place) env) path (Then follow)
  | _ -> invalid_arg "Prove.compute"

(* The type arguments of a predicate about a call. *)
and tested (d : Resolved.definition) types f extra = Instance.test d.func (List.map (Instance.apply types) (f.inputs @ extra))

(* Continue with the one result of a promised call, knowing only its rule. *)
and receive t s ~at library ~types callee guard args path k =
  let f = callee.func and promise = Promise.of_library library callee in
  let kept premises accepted =
    String.concat " " ((Promise.proof promise :: List.map Spelling.ty types) @ premises @ [ accepted ]) in
  let requirement = Option.map (requires (Some library) f) guard in
  let rule = List.assoc (Option.get (rule Ensures f)).predicate library.definitions in
  answered t s ~at { promise; instance = types; contract = Goal.contract library f.name; kept; requirement; guard; rule = Some rule } args path k

(* Does AnTT see that this value has a case of its own? *)
and fills (shape : Resolved.shape) (value : Path.value) =
  match shape.made, value with
  | None, _ -> true
  | Some (tag, shapes), Made (other, values) -> tag = other && List.for_all2 fills shapes values
  | _ -> false

and computes (callee : Resolved.definition) args =
  match callee.structure with
  | Some { places; cases } -> List.exists (fun (shapes, _) -> List.for_all2 (fun place shape -> fills shape (List.nth args place)) places shapes) cases
  | None -> false

(* The definition of a recursive function can be followed for a value whose constructor is known.
   Any other call only gives what was proved about the function. *)
and rely ?(inside = false) t s ~at ~types callee guard args path k =
  if computes callee args then look t s ~types callee args path k
  else if (not inside) && readable t s ~types callee args then opened t s ~at ~types callee guard args path k
  else
    let before = path.answers in
    let follow value (path : Path.t) =
      let rest = continue s k value in
      if path.answers == before then rest path else learn t s ~inside (List.hd path.answers) path rest in
    finished ~inside t s ~at ~types callee guard args path (Then follow)

and opened t s ~at ~types callee guard args path k =
  if t.opens = Instead then unfold t s ~at ~types callee guard args path k
  else
    let before = path.answers in
    let output = Instance.apply types callee.func.output in
    let follow answer (path : Path.t) =
      if path.answers == before then continue s k answer path
      else
        let returned value path =
          let same = fresh t in
          lambda same (agree t s output answer value same path (continue s k answer)) in
        let (call : Path.call), _ as one = List.hd path.answers in
        because t callee one [ 0, List.hd call.arguments, "refl" ] (unfold t s ~at ~types callee guard args path (Then returned)) in
    finished t s ~at ~types callee guard args path (Then follow)

(* Is this a call with the arguments of the property that is being proved, or with constants? A
   string can also be made of these. *)
and readable t s ~types (callee : Resolved.definition) args =
  let own = List.map2 (spell t) s.goal.func.inputs s.arguments in
  let rec made ty (arg : Path.value) =
    Path.constant arg || List.mem (spell t ty arg) own
    || match arg with
       | Buffer { made = Joined (a, b); _ } -> made ty (Buffer a) && made ty (Buffer b)
       | Buffer { made = Part (a, _); _ } -> made ty (Buffer a)
       | Buffer { made = Constant _; _ } -> true
       | Buffer { made = Looped { loop; types; inputs; _ }; _ } ->
         List.for_all2 made (List.map (Instance.apply types) (List.assoc loop t.functions).func.inputs) inputs
       | _ -> false in
  t.opens <> Nothing && Grown.possible callee && List.mem_assoc callee.func.name t.proved
  && List.for_all2 made (List.map (Instance.apply types) callee.func.inputs) args

(* Name such evidence for [use], which takes the result and the proof that it is the result. *)
and returning t evidence use =
  let name = fresh t in
  Printf.sprintf "(let %s = %s in %s)" name evidence (use [ name ^ ".0"; name ^ ".1.1.1" ])

(* The function for these arguments and any number of steps, the proof that more steps don't matter,
   and the number that is enough. *)
and counted t ~types (callee : Resolved.definition) args =
  let f = callee.func in
  let inputs = List.map (Instance.apply types) f.inputs in
  let texts = List.map2 (spell t) inputs args in
  let at name = lambda Model.left (Text.app (Spelling.instance name (List.map Spelling.ty types)) (Model.left :: Target.low :: Target.high :: texts)) in
  [ at (Model.steps f.name); at (Grown.name f.name) ], Model.total t.layouts (List.combine inputs texts)

(* With enough steps, a call is equal to the definition for one step less. *)
and unfold t s ~at ~types (callee : Resolved.definition) guard args path k =
  if not (List.memq callee t.opened) then t.opened <- callee :: t.opened;
  let name = callee.func.name in
  let steps, total = counted t ~types callee args in
  let known = known t ~types ~run:(Model.run name) ~extra:[] ~contract:(List.assoc name t.proved) [] guard args in
  let enough = evidence t s ~at known args path in
  let body = match callee.body with
    | Compute body -> eval t s (Resolved.instantiate types body) { (parameters callee.func args) with within = Some (callee, types); outer = Some args } path k
    | _ -> invalid_arg "Prove.unfold" in
  returning t enough (fun result -> Text.app "Steps.unfolded" (steps @ (total :: result) @ [ "_"; body ]))

(* A call inside such a definition has the steps of the [outer] one. They are enough for it too,
   because something gets smaller, so its result is the same. *)
and steadily t s ~at ~types (callee : Resolved.definition) guard ~outer args (path : Path.t) proof =
  let name = callee.func.name and inputs = List.map (Instance.apply types) callee.func.inputs in
  let steps, total = counted t ~types callee args and _, most = counted t ~types callee outer in
  let plenty = Ending.plenty t.layouts s.goal path.order (List.map2 (fun ty x -> ty, spell t ty x) inputs outer) in
  let known = known t ~types ~run:(Model.steps name) ~extra:[ most ] ~contract:(snd (List.assoc name t.counted)) [] guard args in
  let enough = evidence ~steps:most t s ~at known args (Path.extend path plenty) in
  returning t enough (fun result -> Text.app "Steps.agree" (steps @ (total :: most :: result) @ [ "_"; proof ]))

and look t s ~types callee args path k =
  match callee.body with
  | Compute body -> eval t s (Resolved.instantiate types body) { (parameters callee.func args) with within = Some (callee, types) } path k
  | _ -> invalid_arg "Prove.look"

(* Once the constructor of an argument is known, the definition says more about an earlier answer.
   While a definition is being followed, this is only done for a constructor without a smaller
   part. It would not end otherwise. The same goes for the function that is being proved, because
   its own proof can only be used for the parts that the theorem names. *)
and learn ?known t s ~inside call path follow =
  match Option.bind known (fun known -> settled t ~known call path) with
  | Some (d, changes) ->
    let same = fresh t in
    let b = List.nth (fst call).Path.arguments 1 in
    let bounds = [ Target.low; Target.high; b ] in
    if not (List.memq d t.exact) then t.exact <- d :: t.exact;
    let look = Text.app "Recursion.telling"
        [ Text.app (Model.run d.func.name) (bounds @ [ b ]); Text.app (Exact.always d.func.name) bounds;
          lambda same (agree t s bool (snd call).Path.value (Path.Bit true) same path follow) ] in
    because t d call changes look
  | None ->
  match news ~known:(Option.value known ~default:[]) t s ~inside call path with
  | None -> follow path
  | Some ((callee : Resolved.definition), inputs, changes, replaced) ->
    let (call : Path.call), (answer : Path.answer) = call in
    let output = Instance.apply call.types callee.func.output in
    let origin = path.origin in
    let returned value (path : Path.t) =
      let path = { path with origin } in
      let same = fresh t in
      lambda same (agree t s output answer.value value same path follow) in
    let followed = List.map (fun text -> callee.func.name, text) replaced in
    let revisited = List.map (fun text -> answer.given, text) replaced @ path.revisited in
    let within = { path with origin = followed @ answer.origin; revisited } in
    because t callee (call, answer) changes (look t s ~types:call.types callee inputs within (Then returned))

(* Does this answer say whether two equal values are equal? It is true then, which isn't known yet. *)
and settled t ~known ((call : Path.call), (answer : Path.answer)) path =
  match call.arguments, answer.value with
  | [ a; b ], Opaque name when call.promise.unit_name = "" && (match Path.bit path name with Some (true, _) -> false | _ -> true) ->
    Option.bind (compares t call.promise.promised) (fun (d : Resolved.definition) ->
      if Exact.has_text d then None else
      let proof = if a = b then Some "refl" else equal ~known (List.hd d.func.inputs) a b in
      Option.map (fun proof -> d, [ 0, b, proof ]) proof)
  | _ -> None

(* The definition that says more about this answer, for which inputs, and which arguments change:
   the place, the new spelling and the proof that it is equal. Last come those whose constructor is
   only known from an equal value. *)
and news ~known t s ~inside ((call : Path.call), (answer : Path.answer)) path =
  match if call.promise.unit_name = "" then List.assoc_opt call.promise.promised t.functions else None with
  | Some ({ Resolved.structure = Some { places; _ }; _ } as callee) ->
    let replaced = ref [] in
    let form place = match List.nth answer.inputs place with
      | Path.Unknown { ty; text; _ } ->
        let found = match List.assoc_opt text path.tags with
          | Some known -> Some known
          | None ->
            let found = form ~known callee answer ty text path in
            if found <> None then replaced := text :: !replaced;
            found in
        Option.map (fun (tag, parts, equation) -> place, ty, tag, parts, equation) found
      | _ -> None in
    let forms = List.filter_map form places in
    let change i other =
      let here (place, _, tag, parts, _) = if place = i then Some (Path.Made (tag, parts)) else None in
      Option.value (List.find_map here forms) ~default:other in
    let inputs = List.mapi change answer.inputs in
    let own = List.mem s.goal.func.name callee.group in
    let known = lazy (equations t path) in
    (* Can a definition go on with a part of this value? Not for ever if the value is known down to its
       last part, such as [S (S O)]. Within a group the claim itself answers for the parts. *)
    let rec goes_on seen ty (tag, parts) =
      let made value = List.find_map (fun (tag, parts, _) -> Some (tag, parts)) (forms_of ~known:(Lazy.force known) path ty value) in
      let part (part, value) =
        Layouts.returns t.layouts ~whole:ty part
        && (own || part <> ty
            || (let text = spell t part value in
                List.mem text seen || match made (text, value) with Some form -> goes_on (text :: seen) ty form | None -> true)) in
      List.exists part (List.combine (List.assoc tag (Option.get (Layouts.constructors t.layouts ty))) parts) in
    let goes_on (_, ty, tag, parts, _) = goes_on [] ty (tag, parts) in
    if forms = [] || ((inside || own) && List.exists goes_on forms) || not (computes callee inputs) then None
    else Some (callee, inputs, List.map (fun (place, ty, tag, parts, equation) -> place, spell t ty (Made (tag, parts)), equation) forms, !replaced)
  | _ -> None

(* The constructor of a value that this one is equal to, with the proof. A call that came from such
   a step of this function doesn't take the same step again. *)
and form ~known (callee : Resolved.definition) (answer : Path.answer) ty text (path : Path.t) =
  if List.mem (callee.func.name, text) answer.origin || List.mem (answer.given, text) path.revisited then None
  else
    let shape (_, (value : Path.value), proof) =
      match value with
      | Made (tag, parts) -> Some (tag, parts, proof)
      | Unknown { text; _ } ->
        Option.map (fun (tag, parts, equation) -> tag, parts, Text.app "Recursion.chain" [ proof; equation ]) (List.assoc_opt text path.tags)
      | _ -> None in
    List.find_map shape (equals ~known ty text)

(* Some arguments of a call are equal to others. [look] shows what follows from the result for those. *)
and because t (callee : Resolved.definition) ((call : Path.call), (answer : Path.answer)) changes look =
  let run = Spelling.instance (Model.run callee.func.name) (List.map Spelling.ty call.types) in
  let replace x place xs = List.mapi (fun i other -> if i = place then x else other) xs in
  let run place arguments = lambda "v₀" (Text.app run (Promise.values callee.given @ (Target.low :: Target.high :: replace "v₀" place arguments))) in
  let result = spell t (Instance.apply call.types callee.func.output) answer.value in
  let rec go arguments known = function
    | [] -> invalid_arg "Prove.because"
    | [ place, _, equation ] -> Text.app "Recursion.learn" [ run place arguments; result; equation; known; look ]
    | (place, text, equation) :: rest ->
      go (replace text place arguments) (Text.app "Recursion.shown" [ run place arguments; result; equation; known ]) rest in
  go call.arguments (Printf.sprintf "(%s.1.1.1 _ refl)" answer.given) changes

(* Two values can turn out to be equal after the calls with them were made. Then two calls with equal
   arguments have equal results, and one of the values says more about the calls with the other. That
   comes last, because it follows a definition, which can have many paths. The answer is [None] if
   there is nothing new. Without [look] it only follows a definition for values that are known down to
   their last part. *)
and revisit t s ~look (path : Path.t) follow =
  let again path = match revisit t s ~look path follow with Some proof -> proof | None -> follow path in
  let known = equations t path in
  let said one = Some (learn ~known t s ~inside:false one path again) in
  let rec pairs = function
    | [] -> None
    | one :: rest ->
      (match List.find_map (fun other -> alike t ~known path one other) rest with
       | None -> pairs rest
       | Some ((callee : Resolved.definition), changes, (other : Path.answer)) ->
         let (call : Path.call), (answer : Path.answer) = one in
         let same = fresh t in
         let found = agree t s (Instance.apply call.types callee.func.output) answer.value other.value same path again in
         Some (because t callee one changes (Printf.sprintf "(%s.1.1.1 _ %s)" other.given (lambda same found)))) in
  let more one = match news ~known t s ~inside:(not look) one path with Some (_, _, _, _ :: _) -> true | _ -> false in
  match compared t s ~known path again with
  | Some proof -> Some proof
  | None ->
  match List.find_opt (fun one -> settled t ~known one path <> None) path.answers with
  | Some one -> said one
  | None ->
    match pairs path.answers with
    | Some proof -> Some proof
    | None -> Option.bind (List.find_opt more path.answers) said

(* The constructors that a value has on this path, each with its parts and the proof that the value is equal to that. *)
and forms_of ~known (path : Path.t) ty (text, (value : Path.value)) =
  let form proof = function
    | Path.Made (tag, parts) -> Some (tag, parts, proof)
    | Unknown { text; _ } -> Option.map (fun (tag, parts, made) -> tag, parts, if proof = "refl" then made else Text.app "Recursion.chain" [ proof; made ]) (List.assoc_opt text path.tags)
    | _ -> None in
  List.filter_map Fun.id (form "refl" value :: List.map (fun (_, other, proof) -> form proof other) (equals ~known ty text))

(* A value has only one constructor. If two are known, this path can't happen when they differ. When they
   are the same, their parts are equal. *)
and compared t s ~known (path : Path.t) follow =
  let within ty (tag, parts, first) (other, others, second) =
    if tag <> other then
      let test = Eliminators.test ty other in
      let no = if first = "refl" then first else Path.field_equal test first in
      Some (leaf t s (Text.app "Machine.conflict" [ no; Path.field_equal test second ]))
    else
      let constructors = Option.get (Layouts.constructors t.layouts ty) in
      let part i (ty', (a, b)) =
        if not (Exact.closed ty && tells t ~known path ty' a b) then None
        else
          let taken = { Exact.ty; tag; index = i } in
          if not (List.mem taken t.taken) then t.taken <- taken :: t.taken;
          let take = Text.app (Exact.take taken) [ spell t ty' a ] in
          let same = fresh t in
          let proof = Path.field_equal take (if first = "refl" then second else Text.app "Recursion.chain" [ Text.app "Recursion.back" [ first ]; second ]) in
          Some (Printf.sprintf "(let %s = %s in %s)" same proof (agree t s ty' a b same path follow)) in
      List.find_map Fun.id (List.mapi part (List.combine (List.assoc tag constructors) (List.combine parts others))) in
  let side ty value =
    match forms_of ~known path ty value with
    | first :: rest -> List.find_map (within ty first) rest
    | [] -> None in
  let sides = List.sort_uniq compare (List.concat_map (fun (e : Path.equation) -> [ e.ty, e.left; e.ty, e.right ]) known) in
  List.find_map (fun (ty, value) -> side ty value) sides

(* Is there something that [agree] can note about two equal values, and that isn't known yet? It can only
   note an equation for a value without a known constructor. *)
and tells t ~known (path : Path.t) ty (value : Path.value) (other : Path.value) =
  let news = match value, other with
    | Unknown _, _ -> Layouts.recursive t.layouts ty
    | Int x, Int y -> Order.prove path.order x y = None || Order.prove path.order y x = None
    | Opaque x, Opaque y when ty = bool ->
      (match Path.bit path x, Path.bit path y with Some (p, _), Some (q, _) -> p <> q | _ -> true)
    | Opaque x, Bit bit -> (match Path.bit path x with Some (known, _) -> known <> bit | None -> true)
    | _ -> false in
  news && (let a = spell t ty value and b = spell t ty other in a <> b && equal ~known ty a b = None)

(* Do these two calls have equal arguments, and results that aren't known to be equal yet? The arguments come first,
   because most calls differ there, and results can need arithmetic. *)
and alike t ~known (path : Path.t) ((call : Path.call), (answer : Path.answer)) ((earlier : Path.call), (other : Path.answer)) =
  match if call.promise.unit_name = "" then List.assoc_opt call.promise.promised t.functions else None with
  | Some (callee : Resolved.definition) when call.promise = earlier.promise && call.types = earlier.types ->
    let output = Instance.apply call.types callee.func.output in
    let place i (ty, (a, b)) = if a = b then Some None else Option.map (fun proof -> Some (i, b, proof)) (equal ~known (Instance.apply call.types ty) a b) in
    let places = List.mapi place (List.combine callee.func.inputs (List.combine call.arguments earlier.arguments)) in
    if List.mem None places || not (tells t ~known path output answer.value other.value) then None else Some (callee, List.filter_map Option.get places, other)
  | _ -> None

(* Two values are equal, by a proof [same]. *)
and agree t s ty (known : Path.value) (value : Path.value) same path follow =
  match known, value with
  | Opaque name, Bit bit ->
    (match Path.bit path name with
     | Some (other, proof) when other <> bit -> leaf t s (Text.app "Machine.conflict" (if bit then [ proof; same ] else [ same; proof ]))
     | Some _ -> follow path
     | None -> follow (Path.record path name bit same))
  | Opaque _, Opaque other when ty = bool ->
    let case bit (path : Path.t) =
      let _, proof = Option.get (Path.bit path other) in
      agree t s ty known (Bit bit) (Text.app "Recursion.chain" [ same; proof ]) path follow in
    choose ~by:"Recursion.either" t s value path (case true) (case false)
  | Int x, Int y ->
    let path = Path.extend path
        [ { left = x; right = y; proof = Text.app "Machine.via" [ same ] }; { left = y; right = x; proof = Text.app "Machine.reverse" [ same ] } ] in
    (match Path.contradiction path with Some proof -> leaf t s proof | None -> follow path)
  | Unknown { text; _ }, (Unknown _ | Made _) ->
    follow { path with equations = { ty; left = text, known; right = spell t ty value, value; same } :: path.equations }
  | _ -> follow path

(* Find out which constructor a value has, and what that says about the calls with this value. *)
and apart t s ~inside ~ty ~text ~fits (path : Path.t) follow =
  let news = not (List.mem_assoc text path.tags) in
  let about (_, (answer : Path.answer)) =
    List.exists (function Path.Unknown { text = other; _ } -> other = text | _ -> false) answer.inputs in
  let calls = if news then List.filter about path.answers else [] in
  let follow found path =
    let rec go calls path = match calls with [] -> follow found path | call :: rest -> learn t s ~inside call path (go rest) in
    go calls path in
  distinguish t s ~ty ~text ~fits path follow

(* A call of a recursive function of this module, after its proof. *)
and finished ?inside t s ~at ~types callee guard args path k =
  match List.assoc_opt callee.func.name t.proved with
  | Some contract -> recurring ?inside t s ~at ~types ~run:(Model.run callee.func.name) ~extra:[] ~contract callee.given guard args path k
  | None ->
    Issue.unsupported ~file:t.file at.span "a proof of your own about %s can't help other functions here. Move it to a module of its own"
      callee.func.name

(* A call within the group. What is being proved holds for a call with one step less. AnTT computes
   a call if it knows the constructors that the definition asks for, and the proof does the same. *)
and again t s ~at callee guard args path k =
  let contract = List.assoc callee t.step and definition = List.assoc callee t.functions in
  let f = contract.func in
  let types = List.init f.arity (fun i -> Param i) in
  if contract.steps = None && computes definition args then
    admitted t s ~at ~types f guard args path @@ fun path ->
    (match definition.body with
     | Compute body -> eval t s body (parameters f args) path k
     | _ -> invalid_arg "Prove.again")
  else
  let given = List.map fst (Promise.functions (List.assoc f.name t.functions).given) in
  let run, extra = if contract.steps = None then Model.run f.name, given else Model.steps f.name, given @ [ Model.left ] in
  admitted t s ~at ~types f guard args path @@ fun path -> recurring t s ~at ~types ~run ~extra ~contract [] guard args path k

and recurring ?inside t s ~at ~types ~run ~extra ~contract given guard args path k =
  let spelled = Text.app (Spelling.instance run (List.map Spelling.ty types)) (Promise.values given @ extra) in
  let program texts = Text.app spelled (Target.low :: Target.high :: texts) in
  answered ?inside t s ~at ~program (known t ~types ~run ~extra ~contract given guard args) args path k

(* What was proved about a function that calls itself. *)
and known t ~types ~run ~extra ~(contract : Goal.t) given guard args =
  let f = contract.func in
  let spelled = List.map Spelling.ty types in
  let inputs = List.map (Instance.apply types) f.inputs in
  let texts = List.map2 (spell t) inputs args in
  let bounds = Target.low :: Target.high :: texts in
  let applied name types given = Text.app (Spelling.instance name (List.map Spelling.ty types)) (given @ bounds) in
  let test extra (d : Resolved.definition) =
    applied (Model.run d.func.name) (tested d types f extra) (Promise.values d.given) in
  let program = applied run types (Promise.values given @ extra) in
  let rule = Option.map (fun r -> List.assoc r.predicate t.functions) (rule Ensures f) in
  (* The proof here has the same promises of libraries, under the same names. *)
  let promises = List.filteri (fun i _ -> i < contract.assumed) contract.binders in
  let kept premises accepted =
    let before = Option.fold ~none:"Promise.always" ~some:(test []) guard in
    let evidence = Text.app (Spelling.instance contract.name spelled) (promises @ premises) in
    let proof = match rule with
      | None -> [ "Promise.settle"; before; program; evidence ]
      | Some rule -> [ "Promise.keep"; before; test [ f.output ] rule; program; evidence ] in
    String.concat " " (proof @ [ accepted ]) in
  let promise = { Promise.unit_name = ""; promised = f.name; needs = [] } in
  let requirement = Option.map (requires None f) guard in
  { promise; instance = types; contract; kept; requirement; guard; rule }

(* The function behind [=] with this name, if it has the theorems of [Exact]. *)
and compares t name =
  match List.assoc_opt name t.compared with
  | Some known -> known
  | None ->
    let known = Option.bind (List.assoc_opt name t.functions) (fun d -> if Exact.possible t.layouts d then Some d else None) in
    t.compared <- (name, known) :: t.compared;
    known

(* The values that are equal on this path: those that a definition gave, and what [=] returned. *)
and equations t (path : Path.t) =
  let given (d : Resolved.definition) = if not (List.memq d t.exact) then t.exact <- d :: t.exact in
  let true_ (answer : Path.answer) proof run arguments =
    Text.app "Recursion.settled" [ Text.app run (Target.low :: Target.high :: arguments); Printf.sprintf "(%s.1.1.1 _ refl)" answer.given; proof ] in
  let told ((call : Path.call), (answer : Path.answer)) =
    match call.arguments, answer.inputs, answer.value with
    (* Proofs look inside the function that compares two strings, so they know that the lengths are
       equal, and what the comparison of the bytes returned. *)
    | [ a; b; start ], Buffer x :: Buffer y :: _, Opaque bit
      when call.promise = { unit_name = ""; promised = Equality.bytes; needs = [] } && start = Term.show Term.zero ->
      let m = Path.length x and n = Path.length y in
      (match Path.bit path bit, compares t Equality.strings_name, Order.prove path.order m n, Order.prove path.order n m with
       | Some (true, proof), Some d, Some le, Some ge ->
         given d;
         let size = Text.app "Machine.antisymmetric" [ le; ge ] in
         let known = true_ answer proof (Model.run Equality.bytes) call.arguments in
         Some { Path.ty = string; left = a, Buffer x; right = b, Buffer y;
                same = Text.app (Exact.only Equality.bytes) [ Target.low; Target.high; a; b; size; known ] }
       | _ -> None)
    | [ a; b ], [ x; y ], Opaque bit when call.promise.unit_name = "" ->
      (match Path.bit path bit, compares t call.promise.promised with
       | Some (true, proof), Some d ->
         let bounds = [ Target.low; Target.high; a; b ] in
         let known = true_ answer proof (Model.run d.func.name) [ a; b ] in
         given d;
         Some { Path.ty = List.hd d.func.inputs; left = a, x; right = b, y; same = Text.app (Exact.only d.func.name) (bounds @ [ known ]) }
       | _ -> None)
    | _ -> None in
  path.equations @ List.filter_map told path.answers

(* The values that this one is equal to by the [known] equations, each with its spelling and a proof. *)
and equals ~known ty text =
  (* Follow each equation at most once. *)
  let rec reach found = function
    | [], _ -> List.rev found
    | (here, before) :: rest, left ->
      let step { Path.left = a, x; right = b, y; same; _ } =
        if a = here then Some (b, y, same) else if b = here then Some (a, x, Text.app "Recursion.back" [ same ]) else None in
      let next, left = List.partition (fun e -> step e <> None) left in
      let further e =
        let there, value, equal = Option.get (step e) in
        there, value, match before with None -> equal | Some proof -> Text.app "Recursion.chain" [ proof; equal ] in
      let next = List.map further next in
      reach (List.rev_append next found) (rest @ List.map (fun (text, _, proof) -> text, Some proof) next, left) in
  reach [] ([ text, None ], List.filter (fun (e : Path.equation) -> e.ty = ty) known)

(* A proof that two spellings are the same value. *)
and equal ~known ty a b = List.find_map (fun (text, _, proof) -> if text = b then Some proof else None) (equals ~known ty a)

(* What an earlier call returned, if this one has equal arguments. *)
and carried t ~program (call : Path.call) inputs args path =
  let spelled i value = spell t (List.nth inputs i) value in
  let known = lazy (equations t path) in
  let same i before now = equal ~known:(Lazy.force known) (List.nth inputs i) before now in
  let from ((other : Path.call), (answer : Path.answer), places) =
    let result output = spell t output answer.value in
    let carry (texts, given) (place, forward, equation) =
      let replace x = List.mapi (fun i other -> if i = place then x else other) texts in
      let equation = if forward then equation else Text.app "Recursion.back" [ equation ] in
      let text = List.nth call.arguments place in
      replace text, fun output -> Text.app "Recursion.carried" [ lambda "v₀" (program (replace "v₀")); result output; equation; given output ^ ".1.1.1" ] in
    let _, given = List.fold_left carry (other.arguments, fun _ -> answer.given) places in
    { answer with inputs = args; origin = path.origin }, given in
  Option.map from (Path.similar path call ~spelled ~same)

(* The proof that a call has a result, with what the contract says about it. *)
and evidence ?steps t s ~at { instance = types; contract; kept; requirement; guard; _ } args path =
  let accepted =
    match guard with
    | None -> "refl"
    | Some guard ->
      let holds ok path = t.help t s ~at (Option.get requirement) ok path (leaf t s) in
      enter t s guard ~types:(tested guard types contract.func []) args path (Then holds) in
  kept (discharge ?steps t s ~at contract ~types args path) accepted

and answered ?inside t s ~at ?program ({ promise; instance = types; contract; rule; _ } as known) args path k =
  let f = contract.func in
  let texts = List.map2 (spell t) (List.map (Instance.apply types) f.inputs) args in
  let key = { Path.promise; types; arguments = texts } in
  match Path.answer path key with
  | Some { given; value; _ } -> Printf.sprintf "(%s.1.1.1 _ %s)" given (continue s k value path)
  | None ->
  match Option.bind program (fun program -> carried t ~program key (List.map (Instance.apply types) f.inputs) args path) with
  | Some (answer, given) ->
    let name = fresh t in
    let path = Path.remember path key { answer with given = name } in
    Printf.sprintf "(let %s = %s in (%s.1.1.1 _ %s))" name (given (Instance.apply types f.output)) name (continue s k answer.value path)
  | None ->
    let kept = evidence t s ~at known args path in
    let answer = fresh t in
    let x = fresh t in
    let value, facts =
      match f.output with
      (* The rule holds for every type, so it can't say that an integer is in range. *)
      | Param i -> Path.known t.layouts (List.nth types i) x
      | general ->
        let ty = Instance.apply types general in
        if Layouts.validity t.layouts ty = Layouts.validity t.layouts general then Path.known t.layouts ~fits:(answer ^ ".1.0") ty x
        else Path.known t.layouts ty x in
    let path = if facts = [] then path else Path.extend path facts in
    let path = if f.check = None then path else Path.record path x true (answer ^ ".1.0") in
    let path = Path.remember path key { given = answer; value; inputs = args; origin = path.origin } in
    let rest =
      match rule with
      | None -> continue s k value path
      | Some rule ->
        let follow ok path = choose t s ok path (continue s k value) (fun _ -> leaf t s "tt") in
        enter ?inside t s rule ~types:(tested rule types f [ f.output ]) (args @ [ value ]) path (Then follow) in
    Printf.sprintf "(let %s = %s in (let %s = %s.0 in (%s.1.1.1 _ (%s.1.1.0 _ %s))))" answer kept x answer answer answer rest

(* Give a rule the actual inputs, and a proof of each premise about them. *)
and discharge ?(steps = Model.left) t s ~at (contract : Goal.t) ~types args (path : Path.t) =
  let f = contract.func and left = steps in
  let itself = List.exists (fun (_, goal) -> goal == contract) t.step || (match t.induction with Some (_, _, goal) -> goal == contract | None -> false) in
  let texts = List.map2 (fun ty arg -> spell ~plain:itself t (Instance.apply types ty) arg) f.inputs args in
  let looser ty value proof =
    match Looser.call t.layouts ~types ty with
    | None -> proof
    | Some turn ->
      let proof = turn { limits = [ Target.low; Target.high ]; value; proof } in
      t.looser <- proof :: t.looser;
      proof in
  let fitting ty arg = looser ty (spell t (Instance.apply types ty) arg) (fitting t s ~at (Instance.apply types ty) arg path) in
  (* Follow an input of the rule and the argument side by side. *)
  let rec meet ty (input : Path.value) (arg : Path.value) =
    match input, arg with
    | Int a, Int b -> [ a.base, b ], []
    | Buffer a, Buffer b ->
      let known = Option.value b.cells ~default:"(λ _ _. tt)" in
      let cells = match Looser.call t.layouts ~types (Fragment.element ty) with
        | None -> known
        | Some _ -> Printf.sprintf "(λ m₀ n₀. %s)" (looser (Fragment.element ty) (Text.app (b.name ^ ".1") [ "m₀"; "n₀" ]) (Text.app known [ "m₀"; "n₀" ])) in
      let cells = Option.map (fun proof -> proof, cells) a.cells in
      [ (Path.length a).base, Path.length b ], Option.to_list cells
    | Unknown { fits; text; _ }, _ ->
      let depth x = Option.map (fun d -> Text.app "pos₀" [ d ]) (Model.depth t.layouts ty x) in
      let depths = match depth text, depth (spell t ty arg) with Some a, Some b -> [ a, Term.atom b ] | _ -> [] in
      depths, List.map (fun proof -> proof, fitting ty arg) (Option.to_list fits)
    | Made (_, xs), Made (_, ys) when Layouts.fields t.layouts ty <> None ->
      let parts = List.map2 (fun ty (x, y) -> meet ty x y) (Option.get (Layouts.fields t.layouts ty)) (List.combine xs ys) in
      List.concat_map fst parts, List.concat_map snd parts
    | _ -> [], [] in
  let met = List.map2 (fun ty (x, y) -> meet ty x y) f.inputs (List.combine contract.inputs args) in
  let optional (_, (i, _, _, fits)) =
    Option.map (fun proof -> proof, fitting (List.nth f.inputs i) (List.nth args i)) fits in
  let terms = List.concat_map fst met and proofs = List.concat_map snd met @ List.filter_map optional contract.options in
  let rec actual (x : Term.t) =
    let base = match x.parts with
      | Some (op, a, b) -> Term.combine op (actual a) (actual b)
      | None -> Option.value (List.assoc_opt x.base terms) ~default:(Term.atom x.base) in
    Term.shift (Term.offset x) base in
  let bound (f : Order.fact) =
    f.proof, at_most t s ~at path "an argument within the limits of this function" (actual f.left) (actual f.right) in
  let bounds = List.map bound contract.facts in
  let limits = List.map (fun (name, proof) -> proof, Goal.limit s.goal name) contract.limits in
  let steps =
    let enough (measure, proof) =
      let { Order.left; right; _ } = Goal.enough measure (Ending.number steps) "" in
      match Goal.prove s.goal path.order (actual left) right with
      | Some found -> proof, found
      | None -> raise (Unbounded at) in
    Option.map enough contract.steps in
  let known = (Model.left, left) :: limits @ bounds @ Option.to_list steps @ proofs @ List.combine contract.arguments texts in
  List.filteri (fun i _ -> i >= contract.assumed) contract.binders
  |> List.map (fun name -> Option.value (List.assoc_opt name known) ~default:name)

(* Name a sum once, so that later operations don't copy its spelling. *)
and share t s z path k checked =
  match k, checked with
  | Result, Some proof when s.goal.range_only -> leaf t s (Text.app "Linear.final" [ proof ])
  | Named follow, _ ->
    let here = scope t s path in
    let x = Scope.name here ?checked z in
    Scope.finish here (follow (Int x))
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
  let positive = at_most t s ~at path "a positive divisor" Multiples.one y in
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
    let here = scope t s path in
    let q = Scope.atom here in
    let r = Scope.atom here in
    Scope.define here q answer;
    Scope.define here r rest;
    let lo, hi = if above then Term.zero, x else x, Term.zero in
    let sign = Option.get (Scope.prove here lo hi) in
    let small : Order.fact =
      let bound name = Text.app (rule name [ x; y ]) [ sign; positive ] in
      if above then { left = Term.shift 1 r; right = y; proof = bound "under" }
      else { left = Term.shift 1 (Term.combine Minus Term.zero y); right = r; proof = bound "over" } in
    Scope.learn here (small :: between lo hi path "fits" q @ between lo hi path "left" r);
    here.path <- { here.path with quotients = ((x, y), (q, r)) :: here.path.quotients };
    let factor =
      if Term.equal y Multiples.one then Some Z.one
      else if y.steps = "" then List.assoc_opt y.base s.goal.anchors else None in
    (match factor with
     | Some factor ->
       Multiples.whole here ~above ~positive x y q r factor;
       Multiples.rounded here x q factor
     | None ->
       (* The program may have made the dividend from a multiple of the divisor. *)
       if Multiples.others here y <> [] && Path.area path q y = None then ignore (Multiples.name here q y));
    Scope.finish here (continue s k (choose q r)) in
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

and multiply t s ~at ~factor ~swapped x path k =
  let here = scope t s path in
  let sum op a b =
    let z = Term.combine op a b in
    Scope.name here ~checked:(fits t s ~at here.path z) z in
  let known n =
    let reuse z =
      let proof = fits t s ~at here.path z in
      Scope.step here (fun body ->
        Text.app "Linear.within" [ Target.low; Target.high; Term.show z; proof; lambda "_" body ]);
      z in
    Option.map reuse (Path.product here.path x n) in
  let y =
    if Z.sign factor = 0 then Term.zero
    else if Z.sign factor > 0 then Resolved.multiple ~known ~plus:(fun _ -> sum Plus) factor x
    else Resolved.multiple ~known:(fun _ -> None) ~plus:(fun _ -> sum Plus) (Z.neg factor) (sum Minus Term.zero x) in
  Scope.finish here (fun path ->
    pair (Product.proof (Term.show x) factor ~swapped) (continue s k (Int y) path))

(* The product of two integers that both vary. *)
and times t s ~at x y (path : Path.t) k =
  let answer v path =
    let proof = fits t s ~at path v in
    if k = Result && s.goal.range_only then leaf t s (Text.app "Linear.final" [ proof ])
    else
      let h = fresh t in
      let path = Path.extend path (Path.within Path.low v Path.high h) in
      Text.app "Linear.within" [ Target.low; Target.high; Term.show v; proof; lambda h (continue s k (Int v) path) ] in
  let here = scope t s path in
  match Path.area path x y with
  | Some v -> answer v path
  | None when Multiples.sign here x = None && Multiples.sign here y = None ->
    let yes = assume t s path [ Term.zero, y ] (fun path -> times t s ~at x y path k) in
    let no = assume t s path [ Term.shift 1 y, Term.zero ] (fun path -> times t s ~at x y path k) in
    Text.app "Machine.total" [ Term.origin; Term.show y; yes; no ]
  | None -> let v = Multiples.name here x y in Scope.finish here (answer v)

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
        lambda equation (settle path (told t s buffer index valid (fun said path ->
          match said with
          | Some (Path.Made ("Some", _), same) -> leaf t s (Text.app "Choice.different" [ same; equation; "refl" ])
          | _ -> continue s k (Made ("None", [])) path))) in
      let equation = fresh t in
      let fits proof =
        if item = int then Text.app "Choice.bounded" [ proof; equation ]
        else
          let condition = Text.app (Option.get (Layouts.validity t.layouts buffer.element)) [ Target.low; Target.high ] in
          Text.app "Machine.carry" [ condition; equation; proof ] in
      let present =
        give path ?fits:(Option.map fits proof) item payload (Present { equation; payload }) (fun value path ->
          let some = continue s k (Path.Made ("Some", [ value ])) in
          settle path (told t s buffer index valid (fun said path ->
            match said with
            | Some (Path.Made ("None", _), same) -> leaf t s (Text.app "Choice.different" [ "refl"; same; equation ])
            | Some (Made ("Some", [ found ]), same) ->
              known_as t s item value found (Text.app "Choice.agree" [ same; equation; "refl" ]) path some
            | _ -> some path))) in
      pair missing (lambda payload (lambda equation present))
    | ty ->
      located t s ~at buffer index ~above:(valid ^ ".0") valid path (fun path ->
        give path ?fits:proof ty (Path.cell buffer index valid) Certain (continue s k)) in
  pair (pair above inside) (lambda valid rest)

(* A character of two strings together is one of the first string or one of the second, and one of a
   part of a string is one of that string. Learn which, and that it is the same. One of a constant is known if its position is. [above] is the
   first half of [valid], that the index is not negative. *)
and located t s ~at (buffer : Path.buffer) index ~above valid path follow =
  let whole = Path.cell buffer index valid in
  match buffer.made with
  | Given | Constant "" -> follow path
  | Constant text ->
    (* In steps from zero, so that AnTT computes the character there. *)
    let place k = Term.shift k Term.zero in
    let below k = Goal.prove s.goal path.order index (place k) in
    (* The least position that the index is known not to exceed. *)
    let rec least lo hi = if lo = hi then lo else let k = (lo + hi) / 2 in if below k <> None then least lo k else least (k + 1) hi in
    let last = String.length text - 1 in
    let k = least 0 last in
    (match below k, Goal.prove s.goal path.order (place k) index with
     | Some up, Some down ->
       let prove = at_most t s ~at path "a position in this constant" in
       let there = pair (prove Term.zero (place k)) (prove (Term.shift 1 (place k)) (Path.length buffer)) in
       let same = Text.app "Machine.sameCell" [ buffer.name; Term.show index; Term.show (place k); valid; there; up; down ] in
       let code = Goal.literal s.goal (Z.of_int (Char.code text.[k])) in
       follow (Path.extend path (Scope.equal (Term.atom whole) code same))
     | _ -> follow path)
  | Joined (a, b) ->
    let path = Path.extend path (own_size a @ own_size b) in
    let rule name proofs = Text.app ("Pieces." ^ name) ([ Term.show (Path.length buffer); a.name; b.name; Term.show index; valid ] @ proofs) in
    let side left right take =
      let proof = fresh t in
      let path = Path.extend path [ ({ left; right; proof } : Order.fact) ] in
      lambda proof (match Path.contradiction path with Some proof -> leaf t s proof | None -> take proof path) in
    let first = side (Term.shift 1 index) (own_length a) (fun below path ->
      moved t s ~at ~whole a index ~above below (rule "first" [ below ]) path follow) in
    let second = side (own_length a) index (fun past path ->
      let place = Term.combine Minus index (own_length a) in
      let prove = at_most t s ~at path "a position in the second string" in
      let above = prove Term.zero place in
      let below = prove (Term.shift 1 place) (own_length b) in
      moved t s ~at ~whole b place ~above below (rule "second" [ past; pair above below ]) path follow) in
    Text.app "Machine.total" [ Term.show (own_length a); Term.show index; second; first ]
  | Looped _ ->
    let fits = Option.map (fun cells -> Text.app cells [ Term.show index; valid ]) buffer.cells in
    let known, facts = Path.known t.layouts ?fits buffer.element whole in
    let path = if facts = [] then path else Path.extend path facts in
    let learn said path = match said with
      | Some (value, same) -> known_as t s buffer.element known value same path follow
      | None -> follow path in
    told t s buffer index valid learn path
  | Part (a, from) ->
    let path = Path.extend path (own_size a) in
    let place = Term.combine Plus from index in
    let prove = at_most t s ~at path "a position in this part of a string" in
    let above = prove Term.zero place in
    let below = prove (Term.shift 1 place) (own_length a) in
    let same = Text.app "Pieces.piece" [ a.name; Term.show from; Term.show (Path.length buffer); Term.show index; valid; pair above below ] in
    moved t s ~at ~whole a place ~above below same path follow

(* What the loop that made this array computes at a position, with the proof that it is the element there. *)
and told t s (buffer : Path.buffer) index valid follow path =
  match buffer.made with
  | Looped { loop; types; inputs; given } ->
    let same = fresh t in
    let look = compute t s ~types (List.assoc loop t.functions) inputs index path (fun value path ->
      lambda same (follow (Some (value, same)) path)) in
    Text.app (given ^ ".1.1.0.1") [ Term.show index; valid; "_"; look ]
  | _ -> follow None path

(* Two values are equal, by a proof [same], and what the second one is says what the first one is. *)
and known_as t s ty (known : Path.value) (value : Path.value) same (path : Path.t) follow =
  match known, value with
  | Unknown { text; _ }, Made (tag, parts) when not (List.mem_assoc text path.tags) ->
    follow (Path.mark path ~ty text tag parts same ~tags:(List.map fst (Option.get (Layouts.choices t.layouts ty))))
  | Unknown _, Unknown { text; _ } when List.mem_assoc text path.tags ->
    let tag, parts, equation = List.assoc text path.tags in
    known_as t s ty known (Made (tag, parts)) (Text.app "Recursion.chain" [ same; equation ]) path follow
  | Made (_, xs), Made (_, ys) when Layouts.fields t.layouts ty <> None ->
    let rec each i types xs ys path =
      match types, xs, ys with
      | ty' :: types, x :: xs, y :: ys ->
        known_as t s ty' x y (Path.field_equal (Layouts.projection ty i) same) path (each (i + 1) types xs ys)
      | _ -> follow path in
    each 0 (Option.get (Layouts.fields t.layouts ty)) xs ys path
  | _ -> agree t s ty known value same path follow

(* The character [whole] is the one at [index] of this other string. Learn that, and go on there. *)
and moved t s ~at ~whole (part : Path.buffer) index ~above below same path follow =
  let valid = pair above below in
  let text = Path.cell part index valid in
  let fits = Option.map (fun cells -> Text.app cells [ Term.show index; valid ]) part.cells in
  let value, facts = Path.known t.layouts ?fits part.element text in
  let facts = facts @ Scope.equal (Term.atom whole) (Term.atom text) same in
  let parts = Path.scalars t.layouts part.element value in
  let path = Path.read path { buffer = part; index; valid; seen = Certain; content = Some value; parts } facts in
  located t s ~at part index ~above valid path follow

(* Read the definition of a property for these arguments. Its proof says that it returns true, so
   every other way through it is impossible. *)
let suppose t s ~at (d : Resolved.definition) (goal : Goal.t) args path follow =
  let f = d.func in
  let texts = List.map2 (spell t) f.inputs args in
  (* A generic property has the same type parameters here. *)
  let types = List.init f.arity (fun i -> Param i) in
  let instance name = Spelling.instance name (List.map Spelling.ty types) in
  let known = Text.app (instance goal.name) (discharge t s ~at goal ~types args path) in
  let returned value path =
    let p = fresh t in
    let impossible proof = leaf t s (Text.app "Machine.conflict" [ proof; p ]) in
    lambda p
      (match (value : Path.value) with
       | Bit true -> follow path
       | Bit false -> impossible "refl"
       | Opaque name ->
         (match Path.bit path name with
          | Some (true, _) -> follow path
          | Some (false, proof) -> impossible proof
          | None -> follow (Path.record path name true p))
       | _ -> invalid_arg "Prove.suppose") in
  let looked = look t s ~types d args path (Then returned) in
  let run = Text.app (instance (Model.run f.name)) (Target.low :: Target.high :: texts) in
  Text.app "Recursion.suppose" [ "(λ b. b ≡ true)"; run; known; looked ]
