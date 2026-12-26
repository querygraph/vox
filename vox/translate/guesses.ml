(* Rules that Vox finds for the functions inside others.

   A loop, a fold or an inner function is proved for every value that its arguments could have. If
   that is too much to ask, run the function around it on some inputs, and look at the values that
   really come up. What is always true there is a guess, such as [0 <= count] or
   [low <= Iarray.length shelf]. Then drop every guess that has no proof, assuming the others,
   until all the rest have one. They become rules of the inner function like any other, so a
   wrong one can't make a proof pass.

   A merge sort ends because the halves of a list with at least two elements are shorter than the
   list. For a function like that, guess also how long the lists in the results of others are. *)
open Program

(* The part at [index] of a value that has the constructor [tag]. It is the only constructor of a
   tuple, whose tag is [""], and of a record. *)
type step = { whole : ty; tag : string; only : bool; parts : ty list; index : int }

(* Something that a guess compares. The arguments and the result are those of the inner function, or
   an integer inside them, such as the [sum] in [Some { count; sum }]. *)
type side = Argument of int * step list | Length of int | Result of step list | Constant of Z.t | Largest_integer | Depth of side  (* How long this list is. *)

(* It says nothing about a value without such a part, as [None] here, or if the right side isn't
   more than [over]. It can also ask that the first side of
   [given] is less than the second. *)
type guess = { left : side; strict : bool; right : side; over : Z.t option; given : (side * side) option }

let claim ?over ?given ?(strict = false) left right = { left; strict; right; over; given }

(* The guesses about the arguments of a function, and those about its result. *)
type rules = { before : guess list; after : guess list }

(* {1 What comes up} *)

let most_inputs = 300
let most_rows = 5000

type row = { arguments : Native.value list; result : Native.value option }

(* The ways to the integers inside a value, a few levels down. A type that contains itself has no end of them. *)
let deepest = 3
let most_parts = 6

let ways here layouts ty =
  let rec go depth ty =
    if here ty then [ [] ]
    else if depth = 0 || Layouts.recursive layouts ty then []
    else
      let only = Layouts.fields layouts ty <> None in
      let through (tag, parts) =
        List.concat (List.mapi (fun index part -> List.map (fun rest -> { whole = ty; tag; only; parts; index } :: rest) (go (depth - 1) part)) parts) in
      List.concat_map through (Option.value (Layouts.constructors layouts ty) ~default:[]) in
  List.filteri (fun i _ -> i < most_parts) (go deepest ty)

let integers = ways (fun ty -> ty = int)
let lists = ways (function Data ("list", _) -> true | _ -> false)

(* The functions whose results a function depends on that calls itself with more than a part of its
   argument. It may need to know how long these are, or how the numbers that they count compare with
   the length of a list. *)
let shortening layouts all known =
  let counts (_, (d : Resolved.definition)) = if d.func.recursive && d.structure = None && List.exists (fun ty -> lists layouts ty <> []) d.func.inputs then Some d.func.name else None in
  let used name = List.filter (fun (f : func) -> f.name <> name) (Samples.reach all [ name ]) in
  let answers (f : func) =
    f.recursive && List.exists (fun ty -> lists layouts ty <> []) f.inputs
    && (f.output = int || (lists layouts f.output <> [] && rule Ensures f = None)) in
  List.sort_uniq compare (List.map (fun (f : func) -> f.name) (List.filter answers (List.concat_map used (List.filter_map counts known))))

let answers layouts f = f.recursive && top f && integers layouts f.output <> [] && rule Ensures f = None

(* The functions inside [root]. A copy for a type belongs to the one that calls it. *)
let inner all (root : func) =
  let called = Samples.reach all [ root.name ] in
  let within (f : func) =
    (not (top f)) && f.inside = Some (Option.value root.generic ~default:root.name)
    && ((f.generic = None && root.generic = None) || List.memq f called) in
  List.filter within all

let watched ~short layouts (f : func) = f.recursive && ((not (top f)) || answers layouts f || List.mem f.name short)

let observe ~short ~libraries ~layouts target functions ~literals root =
  let root = (List.assoc root.name functions : Resolved.definition).func in
  let rows = Hashtbl.create 8 in
  let watch (f : func) arguments result =
    if watched ~short layouts f then begin
      let known = Option.value (Hashtbl.find_opt rows f.name) ~default:[] in
      if List.compare_length_with known most_rows < 0 then Hashtbl.replace rows f.name ({ arguments; result } :: known)
    end in
  let admits run arguments = match rule Requires root with None -> true | Some r -> Native.holds run r.predicate arguments in
  let one arguments =
    let run = Native.start ~libraries ~layouts target functions in
    try if admits run arguments then ignore (Native.call { run with watch } root arguments)
    with Native.Stopped _ | Native.Endless -> () in
  let inputs = Samples.inputs target ~literals layouts root in
  let step = 1 + List.length inputs / most_inputs in
  List.iteri (fun i arguments -> if i mod step = 0 then one arguments) inputs;
  rows

let long list = Z.of_int (List.length (Native.elements list))

let rec part steps (value : Native.value) =
  match steps, value with
  | [], value -> Some value
  | { index; _ } :: rest, Together parts -> part rest (List.nth parts index)
  | { index; _ } :: rest, Record fields -> part rest (snd (List.nth fields index))
  | { tag = "Some"; _ } :: rest, Optional (Some value) -> part rest value
  | { tag; index; _ } :: rest, Constructor (own, parts) when own = tag -> part rest (List.nth parts index)
  | _ -> None

let rec value row side =
  let integer = function Some (Native.Integer n) -> Some n | _ -> None in
  match side with
  | Constant n -> Some n
  | Largest_integer -> Some (Z.of_int max_int)  (* This only judges a guess, which still needs a proof. *)
  | Depth (Argument (i, steps)) -> Option.map long (part steps (List.nth row.arguments i))
  | Depth (Result steps) -> Option.map long (Option.bind row.result (part steps))
  | Depth side -> value row side
  | Argument (i, steps) -> integer (part steps (List.nth row.arguments i))
  | Length i -> (match List.nth row.arguments i with Array { length; _ } -> Some length | _ -> None)
  | Result steps -> integer (Option.bind row.result (part steps))

(* What holds in every row. A few runs may stay below a limit, so guess the next constants too. *)
let most_limits = 4

let guesses rows ~sides ~constants =
  let holds test a b =
    let seen = List.filter_map (fun row -> match value row a, value row b with Some x, Some y -> Some (test x y) | _ -> None) rows in
    seen <> [] && List.for_all Fun.id seen in
  let compare_ a b =
    if holds Z.lt a b then Some (claim a b ~strict:true)
    else if holds Z.leq a b then Some (claim a b)
    else None in
  let about side =
    let limit left right = if holds Z.leq left right then Some (claim left right) else None in
    let first = List.filteri (fun i _ -> i < most_limits) in
    first (List.filter_map (fun n -> limit (Constant n) side) (List.rev constants))
    @ first (List.filter_map (fun n -> limit side (Constant n)) constants) in
  let fixed = function Length _ -> true | _ -> false in
  let pairs = List.concat_map (fun a -> List.filter_map (fun b -> if a = b || (fixed a && fixed b) then None else compare_ a b) sides) sides in
  if rows = [] then [] else List.concat_map about (List.filter (fun s -> not (fixed s)) sides) @ pairs

let sides layouts f =
  let argument i ty = if Fragment.array ty then [ Length i ] else List.map (fun steps -> Argument (i, steps)) (integers layouts ty) in
  List.concat (List.mapi argument f.inputs)

(* No list in the result is longer than one in the arguments, or it is shorter than one with at
   least one or two elements. That can depend on an integer, as in [drop n l], and [take n l] has no
   more than [n] elements. A result that is an integer may count the elements of a list. Then it is
   their number, or the largest integer if there are more. *)
let shorter layouts rows (f : func) =
  let arguments = List.concat (List.mapi (fun i ty -> List.map (fun steps -> Depth (Argument (i, steps))) (lists layouts ty)) f.inputs) in
  let results = List.map (fun steps -> Depth (Result steps)) (lists layouts f.output) in
  let numbers = List.concat (List.mapi (fun i ty -> if ty = int then [ Argument (i, []) ] else []) f.inputs) in
  let holds g =
    let applies row = match Option.map (fun (a, b) -> value row a, value row b) g.given with Some (Some a, Some b) -> Z.lt a b | _ -> true in
    let test row = (not (applies row)) || match value row g.left, value row g.right with
      | Some a, Some b -> (match g.over with Some n when Z.leq b n -> true | _ -> if g.strict then Z.lt a b else Z.leq a b)
      | _ -> true in
    List.for_all test rows in
  let about left right =
    let always = List.filter holds [ claim left right; claim left right ~strict:true ~over:Z.zero; claim left right ~strict:true ~over:Z.one ] in
    let sometimes number = claim left right ~strict:true ~over:Z.zero ~given:(Constant Z.zero, number) in
    always @ if List.exists (fun g -> g.strict) always then [] else List.filter holds (List.map sometimes numbers) in
  let at_most left right = List.filter holds [ claim left right ~over:Z.minus_one ] in
  let counting count list = [ claim count list; claim list count ~given:(count, Largest_integer) ] in
  let each about others left = List.concat_map (about left) others in
  if rows = [] then []
  else if f.output = int then List.filter holds (each counting arguments (Result []))
  else List.concat_map (each about arguments) results @ List.concat_map (each at_most numbers) results

(* Everything that seems to be true of a function. *)
let first_guesses ~short layouts rows ~constants (f : func) =
  let sides = sides layouts f in
  let results = List.map (fun steps -> Result steps) (integers layouts f.output) in
  let returned = List.filter (fun row -> row.result <> None) rows in
  let about_result g = List.mem g.left results || List.mem g.right results in
  { before = if top f then [] else guesses (List.filter (fun row -> row.result = None) rows) ~sides ~constants;
    after = (if results = [] then [] else List.filter about_result (guesses returned ~sides:(results @ sides) ~constants))
            @ if List.mem f.name short then shorter layouts returned f else [] }

(* Without the limits that follow from a closer one. *)
let closest guesses =
  let weaker a b =
    match a, b with
    | { left = Constant m; right; _ }, { left = Constant n; right = other; _ } -> right = other && Z.lt m n
    | { left; right = Constant m; _ }, { left = other; right = Constant n; _ } -> left = other && Z.gt m n
    | { over = Some m; _ }, { over = Some n; _ } -> { a with over = b.over } = b && Z.gt m n
    | _ -> false in
  (* Under another condition it says something else. *)
  List.filter (fun a -> not (List.exists (fun b -> a.given = b.given && weaker a b) guesses)) guesses

(* {1 A program with these rules} *)

(* Slots that a function doesn't use yet. *)
let slots first =
  let next = ref first in
  fun () -> let slot = !next in incr next; slot

(* [fresh] gives a slot that nothing else has. *)
let expression { left; strict; right; over; given } ~fresh ~argument ~(result : expr) =
  let make ty term = { term; ty; span = result.span } in
  let pattern pattern_type shape = { shape; pattern_type; pattern_span = result.span } in
  (* Go on with the part of [e], if it is there. *)
  let rec inside (e : expr) steps go =
    match steps with
    | [] -> go e
    | { whole; tag; only; parts; index } :: rest ->
      let slot = fresh () in
      let own i ty = pattern ty (if i = index then Bind { slot; name = "part" } else Any) in
      let own = List.mapi own parts in
      let shape = match whole with
        | Data (family, _) -> Case { constructor = { family; tag }; parts = own; width = if only then Some (List.length parts) else None }
        | _ -> Product own in
      let case pattern body = { pattern; guard = None; admitted = None; body } in
      let found = case (pattern whole shape) (inside (make (List.nth parts index) (Var slot)) rest go) in
      let otherwise = case (pattern whole Any) (make bool (Make ({ family = "bool"; tag = "true" }, []))) in
      make bool (Match (e, if only then [ found ] else [ found; otherwise ])) in
  let rec side it go =
    match it with
    | Depth list -> side list (fun e -> go (make int (Primitive { name = "depth"; family = None; args = [ e ]; wraps = false })))
    | Constant n -> go (make int (Integer n))
    | Largest_integer -> go (make int Largest)
    | Argument (i, steps) -> inside (argument i) steps go
    | Length i -> go (make int (Primitive { name = "Iarray.length"; family = None; args = [ argument i ]; wraps = false }))
    | Result steps -> inside result steps go in
  let compare_ name a b = make bool (Primitive { name; family = Some "int"; args = [ a; b ]; wraps = false }) in
  let test left right = compare_ (if strict then "<" else "<=") left right in
  let unless side n rest =
    make bool (Primitive { name = "||"; family = None; args = [ compare_ "<=" side (make int (Integer n)); rest ]; wraps = false }) in
  side left (fun left -> side right (fun right ->
    let body = Option.fold ~none:(test left right) ~some:(fun n -> unless right n (test left right)) over in
    match given with
    | None -> body
    | Some (less, more) ->
      side less (fun less -> side more (fun more ->
        make bool (Primitive { name = "||"; family = None; args = [ compare_ "<=" more less; body ]; wraps = false })))))

(* The same guess with other types. *)
let retype change guess =
  let step s = { s with whole = change s.whole; parts = List.map change s.parts } in
  let rec side = function
    | Argument (i, steps) -> Argument (i, List.map step steps)
    | Result steps -> Result (List.map step steps)
    | Depth inner -> Depth (side inner)
    | (Length _ | Constant _ | Largest_integer) as other -> other in
  { guess with left = side guess.left; right = side guess.right; given = Option.map (fun (a, b) -> side a, side b) guess.given }

(* The type parameters in these types, in order. *)
let parameters types =
  let rec go = function
    | Param i -> [ i ]
    | Data (_, parts) | Tuple parts | Arrow parts -> List.concat_map go parts
    | Capability _ -> [] in
  List.sort_uniq compare (List.concat_map go types)

let both a b = { a with term = Primitive { name = "&&"; family = None; args = [ a; b ]; wraps = false } }

let variable span ty slot = { term = Var slot; ty; span }

(* The rule of [f] with these guesses added to what it says already. *)
let extend known (f : func) kind guesses =
  let types = if kind = Ensures then f.inputs @ [ f.output ] else f.inputs in
  let rec free name = if List.exists (fun (g : func) -> g.name = name) known then free (name ^ "_too") else name in
  let name = free (f.name ^ if kind = Ensures then "_after" else "_before") in
  if guesses = [] then f, []
  else begin
    let old = Option.map (fun r -> fst (Resolve.direct (List.find (fun (g : func) -> g.name = r.predicate) known))) (rule kind f) in
    (* The copies of a library function have one rule together. What is true of one copy may not be true of another. *)
    let shared (g : func) =
      let users = List.filter (fun (user : func) -> List.mem g.name (Groups.links user)) known in
      List.exists (fun (user : func) -> user.name <> f.name) users in
    (* A new rule has only the type parameters that its inputs mention. A call has to find them all,
       and the result of [f] can have more. *)
    let own = parameters types in
    let renamed i = Param (Option.value (List.find_index (( = ) i) own) ~default:i) in
    let change ty = if old = None then Instance.apply (List.init f.arity renamed) ty else ty in
    let types = List.map change types and guesses = List.map (retype change) guesses in
    let bind i ty = { shape = Bind { slot = i; name = Printf.sprintf "x%d" i }; pattern_type = ty; pattern_span = f.span } in
    let params = match old with Some g -> g.params | None -> List.mapi bind types in
    let slot i = Option.get (Resolved.slot (List.nth params i)) in
    let argument i = variable f.span (List.nth types i) (slot i) in
    let result = argument (List.length types - 1) in
    let fresh = slots (match old with Some g -> unused_slot g | None -> List.length types) in
    let tests = List.map (fun g -> expression g ~fresh ~argument ~result) guesses in
    let conjunction = List.fold_left both (List.hd tests) (List.tl tests) in
    let made = match old with
      | Some ({ body = Expression body; _ } as g) ->
        let g = if shared g then { g with name; uid = g.uid ^ ".too" } else g in
        { g with body = Expression (both body conjunction) }
      | Some _ -> invalid_arg "Guesses.extend"
      | None ->
        { f with name; arity = List.length own; uid = f.uid ^ (if kind = Ensures then ".after" else ".before"); recursive = false;
          inside = Some (Option.value f.inside ~default:f.name); public = false; inputs = types; output = bool;
          params; body = Expression conjunction; rules = []; check = None; law = None } in
    let own = { predicate = made.name; rule_file = None; rule_span = f.span; types = None; universal = false } in
    let rules = (kind, own) :: List.remove_assoc kind f.rules in
    let rules = List.filter_map (fun (kind, _) -> Option.map (fun r -> kind, r) (List.assoc_opt kind rules)) rule_kinds in
    { f with rules }, [ made ]
  end

let add declarations rules =
  let known = functions declarations in
  let each = function
    | Function_def f when List.mem_assoc f.name rules ->
      let { before; after } = List.assoc f.name rules in
      let f, first = extend known f Requires before in
      let f, second = extend known f Ensures after in
      List.map (fun g -> Function_def g) (first @ second @ [ f ])
    | d -> [ d ] in
  let all = List.concat_map each declarations in
  (* An extended rule replaces the one before. *)
  let made = List.filter_map (function Function_def f -> Some f | Data_type _ -> None) all in
  let latest (f : func) = List.find (fun (g : func) -> g.name = f.name) (List.rev made) in
  List.filter (function Function_def f -> latest f == f | Data_type _ -> true) all

(* {1 Which guesses have a proof} *)

(* The same program, with an assertion for each guess where it has to hold. *)
let ask declarations numbered =
  let assert_ ~fresh body (i, g) ~argument ~result = { body with term = Assert { test = expression g ~fresh ~argument ~result; check = guess i; callee = None; body } } in
  let all name kind = List.filter_map (fun (i, (f, k, guess)) -> if f = name && k = kind then Some (i, guess) else None) numbered in
  let guessed_about name = List.exists (fun (_, (f, _, _)) -> f = name) numbered in
  let change (f : func) =
    (* Each argument needs a name. *)
    let f = if guessed_about f.name then fst (Resolve.direct f) else f in
    let unused = slots (unused_slot f) in
    let fresh ty span =
      let slot = unused () in
      { shape = Bind { slot; name = "x" }; pattern_type = ty; pattern_span = span }, variable span ty slot in
    let rec calls e =
      let e = map_children calls e in
      match e.term with
      | Call (name, args) when all name Requires <> [] ->
        let name_ arg (binds, args) =
          match arg.term with
          | Var _ | Integer _ -> binds, arg :: args
          | _ -> let p, x = fresh arg.ty arg.span in (p, arg) :: binds, x :: args in
        let binds, args = List.fold_right name_ args ([], []) in
        let call = { e with term = Call (name, args) } in
        let checked = List.fold_right (fun guess body -> assert_ ~fresh:unused body guess ~argument:(List.nth args) ~result:call) (all name Requires) call in
        List.fold_right (fun (p, arg) body -> { e with term = Let (p, arg, body) }) binds checked
      | _ -> e in
    let mine = all f.name Ensures in
    let argument i = variable f.span (List.nth f.inputs i) (Option.get (Resolved.slot (List.nth f.params i))) in
    let rec returns e =
      match e.term with
      | Let (p, value, body) -> { e with term = Let (p, value, returns body) }
      | If (test, yes, no) -> { e with term = If (test, returns yes, returns no) }
      | Match (subject, cases) -> { e with term = Match (subject, List.map (fun (c : case) -> { c with body = returns c.body }) cases) }
      | Assert a -> { e with term = Assert { a with body = returns a.body } }
      | Raise _ | Unreachable _ -> e
      | _ ->
        let p, x = fresh e.ty e.span in
        { e with term = Let (p, e, List.fold_right (fun guess body -> assert_ ~fresh:unused body guess ~argument ~result:x) mine x) } in
    let body = map_body calls f.body in
    { f with body = if mine = [] then body else map_body returns body } in
  List.map (function Function_def f -> Function_def (change f) | d -> d) declarations

(* Drop guesses until the rest have a proof. [gaps] says where proofs stop. If something else is
   missing too, keep the guesses that hold, so that the error is about that. A proof that stops there
   may not have come to every guess, so a [patient] search goes on to the others. *)
let most_paths = 10000

let rec settle ?(patient = false) ?(cases = most_paths) gaps declarations rules =
  let list (name, { before; after }) =
    List.map (fun g -> name, Requires, g) before @ List.map (fun g -> name, Ensures, g) after in
  let numbered = List.mapi (fun i g -> i, g) (List.concat_map list rules) in
  if numbered = [] then None
  else
    match gaps ~patient ~cases (ask (add declarations rules) numbered) with
    | [], _ -> Some rules
    | places, cases ->
      if not (List.exists guessed places) then if patient then Some rules else settle ~patient:true ~cases gaps declarations rules
      else
        let wrong name kind g = List.exists (fun (i, other) -> other = (name, kind, g) && List.mem (guess i) places) numbered in
        let keep (name, { before; after }) =
          name, { before = List.filter (fun g -> not (wrong name Requires g)) before; after = List.filter (fun g -> not (wrong name Ensures g)) after } in
        settle ~patient ~cases gaps declarations (List.map keep rules)

(* The program with rules for its inner functions, if there are any that help. *)
let find ~libraries ~layouts ~resolve ~gaps target declarations =
  let all = functions declarations in
  if not (List.exists (fun (f : func) -> f.recursive) all) then None
  else begin
    let known = resolve declarations in
    let short = shortening layouts all known in
    let watched = watched ~short in
    let about root =
      let own = List.filter (fun (f : func) -> f.name = root.name) all @ inner all root in
      let inner = List.filter (watched layouts) own in
      if inner = [] then []
      else
        (* A limit is often in a function that these call. *)
        let used = Samples.reach all (List.map (fun (f : func) -> f.name) (root :: inner)) in
        let literals = Samples.literals used in
        let constants = List.sort_uniq Z.compare (Z.zero :: Z.one :: List.concat_map (fun n -> [ Z.pred n; n; Z.succ n ]) literals) in
        let rows = observe ~short ~libraries ~layouts target known ~literals root in
        (* Another function can share a copy of [List.nth_opt]. The runs of [root] don't show what that one gives it. *)
        let shared (f : func) = from_list f && List.exists (fun g -> not (List.memq g own) && List.mem f.name (calls g)) all in
        let guess f guesses = if shared f then { guesses with before = [] } else guesses in
        let rules = List.map (fun (f : func) -> f.name, guess f @@ first_guesses ~short layouts (Option.value (Hashtbl.find_opt rows f.name) ~default:[]) ~constants f) inner in
        let mine (f : func) = f.name = root.name || f.inside = Some (Option.value root.generic ~default:root.name) in
        let proved = Option.value (settle (gaps ~mine) declarations rules) ~default:[] in
        List.map (fun (name, { before; after }) -> name, { before = closest before; after = closest after }) proved in
    (* The other functions have the data prover, which needs no rules from here. *)
    let roots = List.filter (fun f -> top f && List.mem_assoc f.name known) all in
    match List.concat_map about roots with
    | [] -> None
    | rules -> Some (add declarations rules)
  end
