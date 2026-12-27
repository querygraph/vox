(* Compare the resolved program, which the model and the proof search read, with the compiler's
   typed program on small and extreme inputs. The kernels can only check a proof about the
   resolved program, so a mistake in resolving it could go unnoticed. Two interpreters that
   share nothing but the arithmetic have to agree. *)
open Program

type value = Native.value

(* An operation has no answer: an overflow, a position outside an array, a false condition. *)
exception Unsafe
exception Raised of string

type environment = {
  layouts : Layouts.t;
  locals : (int * value) list;
  shared : (int * (unit -> value)) list;
  functions : (string * Resolved.definition) list;  (* Those of the module that is running. *)
  calls : int ref;  (* How many more calls of recursive functions to follow. *)
}

let start ?(functions = []) ?(calls = ref Native.patience) layouts = { layouts; locals = []; shared = []; functions; calls }
let bind slot value env = match slot with None -> env | Some slot -> { env with locals = (slot, value) :: env.locals }

(* A character is its code here. *)
let rec plain : value -> value = function
  | Character c -> Integer (Z.of_int (Char.code c))
  | Optional v -> Optional (Option.map plain v)
  | Record fields -> Record (List.map (fun (label, v) -> label, plain v) fields)
  | Function f -> Function { f with usual = plain f.usual; except = Option.map (fun (e : Native.except) -> { e with special = plain e.special; other = plain e.other }) f.except }
  | Array a -> Array { a with default = plain a.default; cells = List.map (fun (i, v) -> i, plain v) a.cells }
  | Constructor (tag, parts) -> Constructor (tag, List.map plain parts)
  | Together parts -> Together (List.map plain parts)
  | (Integer _ | Boolean _) as v -> v

(* A value with a constructor, and one for a constructor with its parts. *)
let apart : value -> string * value list = function
  | Optional None -> "None", []
  | Optional (Some v) -> "Some", [ v ]
  | Constructor (tag, parts) -> tag, parts
  | _ -> invalid_arg "Meaning.apart"

let integer = Native.integer
let boolean = Native.boolean
let length : value -> Z.t = function Array a -> a.length | _ -> invalid_arg "Meaning.length"

let read array i = if Z.sign i < 0 || Z.geq i (length array) then raise Unsafe else Native.cell i array

let rec eval (target : Target.t) env (e : Resolved.expr) : value =
  let sub = eval target env in
  let int e = integer (sub e) and bool e = boolean (sub e) in
  let number ?(wraps = false) n : value =
    if Z.geq n target.minimum && Z.leq n target.maximum then Integer n
    else if not wraps then raise Unsafe
    else
      let size = Z.succ (Z.sub target.maximum target.minimum) in
      Integer (Z.add target.minimum (Z.erem (Z.sub n target.minimum) size)) in
  match e.node with
  | Var slot -> List.assoc slot env.locals
  | Integer n -> Integer n
  | Text s -> plain (Native.text s)
  | Boolean b -> Boolean b
  | Limit step -> Integer (if step = Down then target.minimum else target.maximum)
  | Step { step; wraps; operand } -> number ~wraps ((if step = Up then Z.succ else Z.pred) (int operand))
  | Arithmetic { op; wraps; left; right } ->
    let left = int left in
    number ~wraps ((if op = Plus then Z.add else Z.sub) left (int right))
  | Scale { factor; operand; _ } -> number (Z.mul factor (int operand))
  | Multiply (a, b) ->
    let a = int a in
    number (Z.mul a (int b))
  | Divide { part; left; right } ->
    let a = int left in
    let b = int right in
    if Z.sign b = 0 then raise Unsafe else number ((if part = Quotient then Z.div else Z.rem) a b)
  | Compare (op, a, b) ->
    let a = int a in
    let order = Z.compare a (int b) in
    Boolean (match op with Less -> order < 0 | At_most -> order <= 0 | Equal -> order = 0)
  | Is { tag; operand } ->
    Boolean (fst (apart (sub operand)) = tag)
  | Choose (test, yes, no) -> sub (if bool test then yes else no)
  | Make (tag, parts) -> Native.build env.layouts (Resolved.ty e) tag (List.map sub parts)
  | Otherwise label -> List.assoc label env.shared ()
  | Share { label; default; body } ->
    eval target { env with shared = (label, fun () -> eval target env default) :: env.shared } body
  | Switch { subject; arms } ->
    let tag, parts = apart (sub subject) in
    let _, slots, body = List.find (fun (other, _, _) -> other = tag) arms in
    eval target (List.fold_left2 (fun env slot v -> bind slot v env) env slots parts) body
  | Bind (slot, a, body) -> let value = sub a in eval target (bind slot value env) body
  | Length a -> Integer (length (sub a))
  | Slice (s, from, size) ->
    let s = sub s in
    let from = int from in
    Native.slice s from (int size)
  | Join (size, a, b) ->
    let length = int size in
    let a = sub a in
    Native.join length a (sub b)
  | Depth a -> Integer (Z.of_int (List.length (Native.elements (sub a))))
  | Read (a, i) -> let array = sub a in read array (int i)
  | Record { base; fields; _ } ->
    let kept = match Option.map sub base with Some (Record kept) -> List.map snd kept | _ -> List.map (fun _ -> Native.Boolean false) fields in
    let field kept = function Some value -> sub value | None -> kept in
    Record (List.combine (Layouts.labels env.layouts (Resolved.ty e)) (List.map2 field kept fields))
  | Field { index; base; _ } ->
    (match sub base with
     | Record fields -> snd (List.nth fields index)
     | Together parts -> List.nth parts index
     | _ -> invalid_arg "Meaning.eval")
  | Assert (test, body) -> if bool test then sub body else raise Unsafe
  | Unreachable _ -> raise Unsafe
  | Succeed e -> sub e
  | Fail message -> raise (Raised message)
  | Apply (f, args) -> let f = sub f in Native.answer f (List.map sub args)
  | Call { callee; guard; args; library; _ } ->
    let args = List.map sub args in
    let functions = match library with Some l -> l.definitions | None -> env.functions in
    call target { env with functions } callee guard args
  | Again { callee; guard; args } -> call target env (List.assoc callee env.functions) guard (List.map sub args)

and call target env callee guard args =
  let compute (d : Resolved.definition) =
    if d.func.recursive then Native.follow env.calls;
    match d.body with
    | Compute body -> eval target (parameters ~layouts:env.layouts ~calls:env.calls ~functions:env.functions d args) body
    | Each { array; index; item } when makes d.func ->
      let env = parameters ~layouts:env.layouts ~calls:env.calls ~functions:env.functions d args in
      let item i = eval target (bind index (Native.Integer i) env) item in
      Native.made ~usual:(Integer Z.zero) d.func.output (length (List.assoc array env.locals)) item
    | _ -> invalid_arg "Meaning.call" in
  let accepted guard = boolean (compute guard) in
  if not (Option.fold ~none:true ~some:accepted guard) then raise Unsafe;
  compute callee

and parameters ~layouts ?calls ~functions (d : Resolved.definition) args =
  List.fold_left2 (fun env p v -> bind (Resolved.slot p) v env) (start ~functions ?calls layouts) d.func.params args

(* One result of a loop, or the only one of anything else. *)
let run ~layouts target functions (d : Resolved.definition) args position =
  let env = parameters ~layouts ~functions d args in
  let array slot = List.assoc slot env.locals in
  let place slot i = bind slot (Native.Integer i) env in
  match d.body with
  | Compute body -> eval target env body
  | Each { index; item; _ } -> eval target (place index position) item
  | Fold { array = a; seed; index; accumulator; step } ->
    let last = Z.to_int (length (array a)) in
    let rec go i value =
      if i = last then value
      else go (i + 1) (eval target (bind (Some accumulator) value (place (Some index) (Z.of_int i))) step) in
    go 0 (eval target env seed)
  | Search { search; array = a; index; test } ->
    let array = array a in
    let rec find i =
      if Z.geq i (length array) then None
      else if boolean (eval target (place (Some index) i) test) = Search.stops_at search then Some i
      else find (Z.succ i) in
    let found = find Z.zero in
    (match search with
      | Any | All -> Boolean ((found <> None) = Search.stops_at search)
      | First_index -> Optional (Option.map (fun i -> Native.Integer i) found)
      | First_item -> Optional (Option.map (fun i -> Native.cell i array) found))
  | Entry _ | Map _ -> invalid_arg "Meaning.run"

let disagrees ~file (f : func) =
  Issue.raise_ ~file ~code:"V501" ~category:"tool" f.span
    "Vox read %s in a way that disagrees with the compiler's program. This is a mistake in Vox, and no proof was issued" f.name

(* Compare one function of a module. Its contract is another program, and is left out. *)
let compare_ ~file ~libraries ~layouts ~(authored : Authored.t) ~literals target functions (d : Resolved.definition) =
  let f = { (Authored.func authored d.func) with rules = []; check = None } in
  let agrees args position =
    match Native.watched ~libraries ~layouts:authored.layouts ~position target authored.functions f (List.map authored.value args) with
    | exception Native.Endless -> true
    | outcome, unsafe ->
    match run ~layouts target functions d (List.map plain args) position with
    | exception Native.Endless -> true
    | value -> (not unsafe) && Result.map plain outcome = Ok (authored.value value)
    | exception Unsafe -> unsafe
    | exception Raised message -> (not unsafe) && outcome = Error (Native.Invalid_argument message) in
  let at args position = if not (agrees args position) then disagrees ~file f in
  let positions args =
    match d.body with
    | Entry _ | Map _ -> []
    | Compute _ | Fold _ | Search _ -> [ Z.zero ]
    | Each { array; _ } -> List.init (Z.to_int (length (List.assoc array (parameters ~layouts ~functions d args).locals))) Z.of_int in
  if not (Cases.faithful d) then disagrees ~file f;
  let inputs = Samples.inputs target ~literals layouts d.func in
  List.iter (fun args -> List.iter (at args) (positions args)) inputs

let check ~file ~libraries ~layouts ~authored ~literals target functions =
  List.iter (fun (_, d) -> compare_ ~file ~libraries ~layouts ~authored ~literals target functions d) functions
