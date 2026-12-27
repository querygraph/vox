(* Run a function as the compiled program would, and note everything that goes wrong.

   This reads the compiler's typed program directly. It does not use the resolved form or
   the branches of the proof search, so it can confirm or reject what they suggest. *)
open Program

type value =
  | Integer of Z.t
  | Boolean of bool
  | Character of char
  | Constructor of string * value list
  | Together of value list  (* A tuple. *)
  | Optional of value option
  | Record of (string * value) list
  | Array of { length : Z.t; default : value; cells : (Z.t * value) list }
      (* Only the cells that differ from [default] are listed. *)
  | Function of { usual : value; except : except option; arity : int }

(* A function gives its usual result, or [other] if its argument at [place] is [special]. *)
and except = { place : int; special : value; other : value }

type fault =
  | Overflow of { operator : string; operands : Z.t list; wrapped : Z.t }
  | Division_by_zero of Z.t
  | Bounds of { index : Z.t; length : Z.t; text : bool }
  | Missing_option
  | False_assertion
  | Broken_requirement of { callee : string; predicate : string; arguments : value list }
  | Broken_round of (string * value) list  (* The invariant of a loop fails for these arguments. *)
  | Broken_promise of { predicate : string; arguments : value list }
  | Broken_invariant of { visited : int; predicate : string; arguments : value list }
  | Broken_step of { before : value; after : value; predicate : string; arguments : value list }
  | Wrong_search of { rule : rule_kind; predicate : string; returned : value; expected : value }
  | Difference of { reference : string; returned : value; expected : value }
  | Raises of string  (* An exception that the rules don't allow. *)
  | False_property

(* Where it goes wrong, and in which round of a loop. *)
type report = { at : expr; fault : fault; searched : int option; visited : int option }

type exception_ = Assert_failure | Division | Invalid_argument of string | Other of string

exception Stopped of exception_  (* The program raises this exception. *)

type run = {
  layouts : Layouts.t;
  target : Target.t;
  functions : (string * Resolved.definition) list;
  libraries : Resolved.library list;
  reply : bool;  (* [invalid_arg] is a permitted answer here. *)
  position : Z.t option;  (* The result of a traversal to compute. *)
  whole : bool;  (* Compute all of them. *)
  faults : report list ref;  (* The latest first. *)
  calls : int ref;  (* How many more calls of recursive functions to follow. *)
  watch : func -> value list -> value option -> unit;  (* Sees every call, before it has a result and after. *)
}

(* A recursive function takes too long to run here, or never returns. *)
exception Endless
let patience = 300

let follow calls = if !calls = 0 then raise Endless else decr calls

let integer = function Integer n -> n | _ -> invalid_arg "expected an integer"
let boolean = function Boolean b -> b | _ -> invalid_arg "expected a Boolean"
let note run at fault = run.faults := { at; fault; searched = None; visited = None } :: !(run.faults)

(* Add the round of a loop to everything that goes wrong in it. *)
let during run mark work =
  let before = List.length !(run.faults) in
  let add () =
    let latest = List.length !(run.faults) - before in
    run.faults := List.mapi (fun i report -> if i < latest then mark report else report) !(run.faults) in
  Fun.protect ~finally:add work

(* A value with the constructor [tag] of this type. *)
let build layouts ty tag parts =
  match ty, parts with
  | Data ("option", _), [] -> Optional None
  | Data ("option", _), part :: _ -> Optional (Some part)
  | Tuple _, _ -> Together parts
  | _ -> if Layouts.fields layouts ty = None then Constructor (tag, parts) else Record (List.combine (Layouts.labels layouts ty) parts)

let ordered name order =
  Boolean (match name with
    | "=" -> order = 0 | "<>" -> order <> 0 | "<" -> order < 0 | ">" -> order > 0
    | "<=" -> order <= 0 | ">=" -> order >= 0 | _ -> invalid_arg "Native.ordered")

let text s =
  let cells = List.mapi (fun i c -> Z.of_int i, Character c) (List.of_seq (String.to_seq s)) in
  Array { length = Z.of_int (String.length s); default = Character '\000'; cells = List.filter (fun (_, c) -> c <> Character '\000') cells }

let cell index = function
  | Array { default; cells; _ } -> Option.value (List.assoc_opt index cells) ~default
  | _ -> invalid_arg "expected an array"

(* One string after another. [Endless] if both are too long to list the characters of one of them. *)
let join length a b =
  match a, b with
  | Array a, Array b ->
    let after (i, v) = Z.add a.length i, v in
    let short (n : Z.t) = Z.leq n (Z.of_int 4096) in
    let all (n : Z.t) array = List.init (Z.to_int n) (fun i -> Z.of_int i, cell (Z.of_int i) array) in
    let inside n = List.filter (fun (i, _) -> Z.lt i n) in
    if a.default = b.default then Array { length; default = a.default; cells = inside a.length a.cells @ List.map after b.cells }
    else if short b.length then Array { length; default = a.default; cells = inside a.length a.cells @ List.map after (all b.length (Array b)) }
    else if short a.length then Array { length; default = b.default; cells = all a.length (Array a) @ List.map after b.cells }
    else raise Endless
  | _ -> invalid_arg "Native.join"

let slice s from length =
  match s with
  | Array s ->
    let inside (i, _) = Z.leq from i && Z.lt i (Z.add from length) in
    Array { s with length; cells = List.map (fun (i, v) -> Z.sub i from, v) (List.filter inside s.cells) }
  | _ -> invalid_arg "Native.slice"

(* What a loop makes. [Endless] if it is too long to list. [usual] is the default of a string. *)
let made ~usual ty (length : Z.t) item =
  if Z.gt length (Z.of_int 4096) then raise Endless;
  let cells = List.init (Z.to_int length) (fun i -> let i = Z.of_int i in i, item i) in
  let default = match cells with
    | _ when ty = string -> usual
    | (_, first) :: _ -> first
    | [] -> Boolean false in
  Array { length; default; cells = List.filter (fun (_, v) -> v <> default) cells }

let answer f arguments =
  match f, arguments with
  | Function { except = Some { place; special; other }; _ }, _ when List.nth arguments place = special -> other
  | Function { usual; _ }, _ -> usual
  | _ -> invalid_arg "expected a function"

(* [fun _ x] for a function that only looks at its second argument. *)
let binders arity except =
  let name i = match except with Some { place; _ } when i = place -> "x" | _ -> "_" in
  "fun " ^ String.concat " " (List.init arity name)

(* How the author would write such a function. *)
let lambda ~show ~usual ~except arity =
  let fun_ = binders arity except in
  match except, usual with
  | None, _ -> Printf.sprintf "(%s -> %s)" fun_ (show usual)
  | Some { special; other = Boolean _; _ }, Boolean usual -> Printf.sprintf "(%s -> x %s %s)" fun_ (if usual then "<>" else "=") (show special)
  | Some { special; other; _ }, _ -> Printf.sprintf "(%s -> if x = %s then %s else %s)" fun_ (show special) (show other) (show usual)

let rec elements = function Constructor ("::", [ x; rest ]) -> x :: elements rest | _ -> []

let byte text i = match cell (Z.of_int i) text with Character c -> c | _ -> invalid_arg "expected a character"

(* The variables that a pattern binds, or nothing if the value is of another kind. *)
let rec matches p value env =
  let all parts values =
    List.fold_left2 (fun env p v -> Option.bind env (matches p v)) (Some env) parts values in
  match p.shape, value with
  | (Any | Omitted), _ -> Some env
  | Bind { slot; _ }, _ -> Some ((slot, value) :: env)
  | Alias (a, b), _ -> Option.bind (matches a value env) (matches b value)
  | Or (a, b), _ -> (match matches a value env with None -> matches b value env | found -> found)
  | Case { constructor = { family = "bool"; tag }; _ }, Boolean b -> if tag = string_of_bool b then Some env else None
  | Case { parts = []; _ }, Optional None -> Some env
  | Case { parts = [ p ]; _ }, Optional (Some v) -> matches p v env
  | Case { constructor; parts; _ }, Constructor (tag, values) -> if constructor.tag = tag then all parts values else None
  | Case { parts; _ }, Record fields -> all parts (List.map snd fields)
  | Product parts, Together values -> all parts values
  | _ -> None

let assign p value env = Option.get (matches p value env)

let rec call run (f : func) arguments =
  run.watch f arguments None;
  let result = compute { run with reply = false } f arguments in
  run.watch f arguments (Some result);
  result

and compute run f arguments =
  if f.recursive then follow run.calls;
  let env = List.fold_left2 (fun env p v -> assign p v env) [] f.params arguments in
  match f.body with
  | Expression { term = Traverse loop; _ } -> traverse run f arguments env loop
  | Expression body -> eval run env body
  | Function_cases _ -> invalid_arg "expected a resolved function"

and traverse run f arguments env { operation; length; index; body; _ } =
  let n = integer (eval run env length) in
  match operation with
  | Search search -> scan run f arguments env search ~length ~index ~body n
  | Fold { accumulator; seed; _ } -> fold run f arguments env ~accumulator ~seed ~index ~body (Z.to_int n)
  | Tabulate | Fill _ | Parallel _ ->
    (* Compute only the result in question. The array can be too large to fill. *)
    match run.position with
    | _ when run.whole ->
      made ~usual:(Character '\000') f.output n (fun i -> eval { run with whole = false } (assign index (Integer i) env) body)
    | Some i when Z.sign i >= 0 && Z.lt i n ->
      let parallel = match operation with Parallel _ -> true | _ -> false in
      let promises = f.check <> None || List.exists (fun kind -> rule kind f <> None) [ Ensures_each; Same_as ] in
      eval { run with reply = parallel && not promises } (assign index (Integer i) env) body
    | _ -> raise (Stopped (Invalid_argument "index out of bounds"))

and scan run f arguments env search ~length ~index ~body n =
  let root = match f.body with Expression e -> e | _ -> body in
  let first test =
    let rec from i =
      if Z.geq (Z.of_int i) n then None
      else if during run (fun report -> { report with searched = Some i }) (fun () -> test (Z.of_int i)) = Search.stops_at search
      then Some i
      else from (i + 1) in
    from 0 in
  let answer found =
    match search, found with
    | (Any | All), _ -> Boolean ((found <> None) = Search.stops_at search)
    | First_index, _ -> Optional (Option.map (fun i -> Integer (Z.of_int i)) found)
    | First_item, _ ->
      let array = match length.term with Primitive { args = a :: _; _ } -> eval run env a | _ -> invalid_arg "Native.scan" in
      Optional (Option.map (fun i -> cell (Z.of_int i) array) found) in
  let found = first (fun i -> boolean (eval run (assign index (Integer i) env) body)) in
  let returned = answer found in
  let kind = Search.criterion search in
  (match rule kind f with
   | Some r when !(run.faults) = [] ->
     let wanted = first (fun i -> holds run r.predicate (arguments @ [ Integer i ])) in
     let expected = answer wanted in
     (* Two equal elements can be at different positions, and nobody can tell. *)
     if returned <> expected && !(run.faults) = [] then begin
       let searched = Some (List.fold_left min max_int (List.filter_map Fun.id [ found; wanted ])) in
       let fault = Wrong_search { rule = kind; predicate = r.predicate; returned; expected } in
       run.faults := { at = root; fault; searched; visited = None } :: !(run.faults)
     end
   | _ -> ());
  returned

and fold run f arguments env ~accumulator ~seed ~index ~body length =
  let root = match f.body with Expression e -> e | _ -> body in
  let round i = Integer (Z.of_int i) in
  let rec visit i value =
    let keep r =
      let arguments = arguments @ [ round i; value ] in
      if not (holds run r.predicate arguments) then
        note run root (Broken_invariant { visited = i; predicate = r.predicate; arguments }) in
    Option.iter keep (rule Invariant f);
    if i = length then value
    else
      let advance () =
        let after = eval run (assign accumulator value (assign index (round i) env)) body in
        let follow r =
          let arguments = arguments @ [ round i; value; after ] in
          if not (holds run r.predicate arguments) then
            note run root (Broken_step { before = value; after; predicate = r.predicate; arguments }) in
        Option.iter follow (rule Step f);
        after in
      visit (i + 1) (during run (fun report -> { report with visited = Some i }) advance) in
  visit 0 (eval run env seed)

and holds run predicate arguments = boolean (call run (List.assoc predicate run.functions).func arguments)

and eval run env (e : expr) =
  let outer = run in
  let last = eval outer env in
  let run = { outer with reply = false } in
  let sub = eval run env in
  let stop fault raised = note run e fault; raise (Stopped raised) in
  match e.term with
  | Var slot -> List.assoc slot env
  | Integer n when e.ty = char -> Character (Char.chr (Z.to_int n))
  | Integer n -> Integer n
  | Text s -> text s
  | Smallest -> Integer run.target.minimum
  | Largest -> Integer run.target.maximum
  | Make ({ family = "bool"; tag }, _) -> Boolean (tag = "true")
  | Make ({ family = "option"; _ }, args) -> Optional (match args with [] -> None | a :: _ -> Some (sub a))
  | Make ({ tag; _ }, args) -> Constructor (tag, List.map sub args)
  | Let (p, value, body) -> eval outer (assign p (sub value) env) body
  | If (test, yes, no) -> last (if boolean (sub test) then yes else no)
  | Match (subject, cases) ->
    let subject = sub subject in
    let rec choose = function
      | [] -> invalid_arg "missing branch"
      | c :: rest ->
        let admits env = match c.guard with None -> true | Some g -> boolean (eval run env g) in
        match matches c.pattern subject env with
        | Some env when admits env -> eval outer env c.body
        | _ -> choose rest in
    choose cases
  | Pair parts -> Together (List.map sub parts)
  | Record { base; fields; _ } ->
    let kept = match Option.map sub base with Some (Record kept) -> kept | _ -> [] in
    let labels = Layouts.labels run.layouts e.ty in
    let field label value = label, match value with Some v -> sub v | None -> List.assoc label kept in
    Record (List.map2 field labels fields)
  | Field { base; label; _ } ->
    (match sub base with Record fields -> List.assoc label fields | _ -> invalid_arg "expected a record")
  | Assert { test = { term = Call (predicate, args); _ }; callee = Some callee; body; _ } ->
    let arguments = List.map sub args in
    if not (holds run predicate arguments) then note run e (Broken_requirement { callee; predicate; arguments });
    last body
  | Assert { test; body; _ } -> if boolean (sub test) then last body else stop False_assertion Assert_failure
  | Unreachable _ -> stop False_assertion Assert_failure
  | Empty_option -> stop Missing_option (Invalid_argument "option is None")
  | Raise { name; message } ->
    if not (outer.reply && message <> None) then note run e (Raises name);
    raise (Stopped (match message with Some m -> Invalid_argument m | None -> Other name))
  | Call (name, args) -> apply run e ~owner:run name (List.map sub args)
  | Apply (slot, args) -> answer (List.assoc slot env) (List.map sub args)
  | Import { unit_name; name; args; _ } ->
    let arguments = List.map sub args in
    let library = List.find (fun (l : Resolved.library) -> l.library = unit_name) run.libraries in
    let owner = { run with functions = library.definitions; libraries = library.below } in
    apply run e ~owner ~prefix:(unit_name ^ ".") name arguments
  | Primitive { name = "&&"; args = [ a; b ]; _ } -> if boolean (sub a) then sub b else Boolean false
  | Primitive { name = "||"; args = [ a; b ]; _ } -> if boolean (sub a) then Boolean true else sub b
  | Primitive { name; args; wraps; _ } ->
    let args = List.map sub args in
    primitive run e name ~wraps args
  | _ -> invalid_arg "Native.eval"

(* Call a function of [owner], which is this module or one of its libraries. *)
and apply run e ~owner ?(prefix = "") name arguments =
  let f = (List.assoc name owner.functions).func in
  let check r =
    if not (holds owner r.predicate arguments) then
      if f.inside <> None then
        let name p = match p.shape with Bind { name; _ } -> name | _ -> "_" in
        note run e (Broken_round (List.map2 (fun p v -> name p, v) f.params arguments))
      else note run e (Broken_requirement { callee = prefix ^ name; predicate = prefix ^ r.predicate; arguments }) in
  Option.iter check (rule Requires f);
  call { owner with position = None; whole = true } f arguments

and primitive run e name ~wraps args =
  let stop fault raised = note run e fault; raise (Stopped raised) in
  let arithmetic exact =
    let { Target.minimum; maximum; _ } = run.target in
    let size = Z.succ (Z.sub maximum minimum) in
    let wrapped = Z.add minimum (Z.erem (Z.sub exact minimum) size) in
    if not (Z.equal wrapped exact || wraps) then
      note run e (Overflow { operator = name; operands = List.map integer args; wrapped });
    Integer wrapped in
  match name, args with
  | "not", [ Boolean b ] -> Boolean (not b)
  | "depth", [ list ] -> Integer (Z.of_int (List.length (elements list)))
  | "~-", [ Integer a ] -> arithmetic (Z.neg a)
  | "+", [ Integer a; Integer b ] -> arithmetic (Z.add a b)
  | "-", [ Integer a; Integer b ] -> arithmetic (Z.sub a b)
  | "*", [ Integer a; Integer b ] -> arithmetic (Z.mul a b)
  | ("/" | "mod"), [ Integer a; Integer b ] ->
    if Z.sign b = 0 then stop (Division_by_zero a) Division else arithmetic ((if name = "/" then Z.div else Z.rem) a b)
  | "Char.code", [ Character c ] -> Integer (Z.of_int (Char.code c))
  | "Char.chr", [ Integer n ] -> Character (Char.chr (Z.to_int n))
  | "Iarray.length", [ Array { length; _ } ] -> Integer length
  | "^", [ Integer length; a; b ] -> join length a b
  | "String.sub", [ s; Integer from; Integer length ] -> slice s from length
  | "Iarray.get", [ (Array { length; _ } as array); Integer index ] ->
    let text = match e.term with Primitive { args = a :: _; _ } -> a.ty = string | _ -> false in
    if Z.sign index < 0 || Z.geq index length then
      stop (Bounds { index; length; text }) (Invalid_argument "index out of bounds")
    else cell index array
  | "=", [ Boolean a; Boolean b ] -> Boolean (a = b)
  | "=", [ Constructor (a, []); Constructor (b, []) ] -> Boolean (a = b)
  | _, [ Integer a; Integer b ] -> ordered name (Z.compare a b)
  | _, [ Character a; Character b ] -> ordered name (Char.compare a b)
  | _ -> invalid_arg "Native.primitive"

let start ~libraries ~layouts ?position target functions =
  { layouts; reply = false; target; functions; position; whole = false; faults = ref []; calls = ref patience; watch = (fun _ _ _ -> ()); libraries }

(* Everything that goes wrong for these arguments, in order. [None] if the function doesn't
   accept them. *)
let faults ~libraries ~layouts ?position target functions (f : func) arguments =
  let run = start ~libraries ~layouts ?position target functions in
  let body = match f.body with Expression e -> e | Function_cases _ -> invalid_arg "Native.faults" in
  let accepted () =
    match rule Requires f with None -> true | Some r -> holds run r.predicate arguments in
  let check () =
    let result = call run f arguments in
    let compare r =
      let expected = call run (List.assoc r.predicate functions).func arguments in
      if expected <> result then note run body (Difference { reference = r.predicate; returned = result; expected }) in
    Option.iter compare (rule Same_as f);
    let promise extra r =
      let arguments = arguments @ extra @ [ result ] in
      if not (holds run r.predicate arguments) then note run body (Broken_promise { predicate = r.predicate; arguments }) in
    Option.iter (promise []) (rule Ensures f);
    Option.iter (promise (List.map (fun i -> Integer i) (Option.to_list position))) (rule Ensures_each f);
    if f.check <> None && result = Boolean false then note run body False_property in
  match if accepted () then (check (); true) else false with
  | true | exception Stopped _ -> Some (List.rev !(run.faults))
  | false -> None
  | exception Endless -> Some (List.rev !(run.faults))

(* What the caller sees. This raises [Endless] if the call takes too long. *)
let outcome ~libraries ~layouts ?position target functions f arguments =
  match call (start ~libraries ~layouts ?position target functions) f arguments with
  | value -> Ok value
  | exception Stopped raised -> Error raised

(* The same, with whether an operation had no answer on the way, even if the program went on. *)
let watched ~libraries ~layouts ?position target functions f arguments =
  let run = start ~libraries ~layouts ?position target functions in
  let outcome = match call run f arguments with value -> Ok value | exception Stopped raised -> Error raised in
  let operation report =
    match report.fault with
    | Overflow _ | Division_by_zero _ | Bounds _ | Missing_option | False_assertion | Broken_requirement _ | Broken_round _ | Raises _ -> true
    | _ -> false in
  outcome, List.exists operation !(run.faults)

(* Does this call of [f] lead to another one of [f] with the same arguments before it is over? Then
   it never ends, because a function that Vox checks always does the same for the same arguments. *)
let repeats ~libraries ~layouts target functions (f : func) arguments =
  let exception Repeated in
  let waiting = ref [] in
  let watch (g : func) arguments result =
    if g.name = f.name then
      match result with
      | Some _ -> waiting := List.tl !waiting
      | None -> if List.mem arguments !waiting then raise Repeated else waiting := arguments :: !waiting in
  match ignore (call { (start ~libraries ~layouts target functions) with watch } f arguments) with
  | () -> false
  | exception Repeated -> true
  | exception (Stopped _ | Endless) -> false
