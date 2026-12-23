(* Compare the resolved program, which the model and the proof search read, with the compiler's
   typed program on small and extreme inputs. The kernels can only check a proof about the
   resolved program, so a mistake in resolving it could go unnoticed. Two interpreters that
   share nothing but the arithmetic have to agree. *)
open Program

type value = Native.value

(* An operation has no answer: an overflow, a position outside an array, a false condition. *)
exception Unsafe
exception Raised of string

type environment = { layouts : Layouts.t; locals : (int * value) list; shared : (int * (unit -> value)) list }

let bind slot value env = match slot with None -> env | Some slot -> { env with locals = (slot, value) :: env.locals }

(* A character is its code here. *)
let rec plain : value -> value = function
  | Character c -> Integer (Z.of_int (Char.code c))
  | Optional v -> Optional (Option.map plain v)
  | Record fields -> Record (List.map (fun (label, v) -> label, plain v) fields)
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

let build ty tag parts : value =
  match ty, parts with
  | Data ("option", _), [] -> Optional None
  | Data ("option", _), v :: _ -> Optional (Some v)
  | Tuple _, _ -> Together parts
  | _ -> Constructor (tag, parts)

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
  | Boolean b -> Boolean b
  | Limit step -> Integer (if step = Down then target.minimum else target.maximum)
  | Step { step; wraps; operand } -> number ~wraps ((if step = Up then Z.succ else Z.pred) (int operand))
  | Arithmetic { op; wraps; left; right } ->
    let left = int left in
    number ~wraps ((if op = Plus then Z.add else Z.sub) left (int right))
  | Scale { factor; operand; _ } -> number (Z.mul factor (int operand))
  | Divide (a, b) ->
    let a = int a in
    let b = int b in
    if Z.sign b = 0 then raise Unsafe else number (Z.div a b)
  | Compare (op, a, b) ->
    let a = int a in
    let order = Z.compare a (int b) in
    Boolean (match op with Less -> order < 0 | At_most -> order <= 0 | Equal -> order = 0)
  | Is { tag; operand } ->
    Boolean (fst (apart (sub operand)) = tag)
  | Choose (test, yes, no) -> sub (if bool test then yes else no)
  | Make (tag, parts) -> build (Resolved.ty e) tag (List.map sub parts)
  | Otherwise label -> List.assoc label env.shared ()
  | Share { label; default; body } ->
    eval target { env with shared = (label, fun () -> eval target env default) :: env.shared } body
  | Switch { subject; arms } ->
    let tag, parts = apart (sub subject) in
    let _, slots, body = List.find (fun (other, _, _) -> other = tag) arms in
    eval target (List.fold_left2 (fun env slot v -> bind slot v env) env slots parts) body
  | Bind (slot, a, body) -> let value = sub a in eval target (bind slot value env) body
  | Length a -> Integer (length (sub a))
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
  | Call { callee; guard; args; _ } ->
    let args = List.map sub args in
    let compute = compute ~layouts:env.layouts target in
    let accepted guard = boolean (compute guard args) in
    if not (Option.fold ~none:true ~some:accepted guard) then raise Unsafe;
    compute callee args

and compute ~layouts target (d : Resolved.definition) args =
  match d.body with
  | Compute body -> eval target (parameters ~layouts d args) body
  | _ -> invalid_arg "Meaning.compute"

and parameters ~layouts (d : Resolved.definition) args =
  List.fold_left2 (fun env p v -> bind (Resolved.slot p) v env) { layouts; locals = []; shared = [] } d.func.params args

(* One result of a loop, or the only one of anything else. *)
let run ~layouts target (d : Resolved.definition) args position =
  let env = parameters ~layouts d args in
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

(* Different steps through the columns, so that equal parts and different ones both occur. *)
let rows columns =
  let height = List.fold_left (fun n column -> max n (List.length column)) 0 columns in
  let row step i =
    let pick j column = List.nth column ((i * (1 + (j * step))) mod List.length column) in
    List.mapi pick columns in
  if columns = [] then [ [] ] else List.concat_map (fun step -> List.init height (row step)) (if List.length columns = 1 then [ 0 ] else [ 0; 1; 2 ])

(* Values that are likely to tell two programs apart. Types that a function leaves open are Booleans. *)
let rec samples (target : Target.t) ~literals layouts ty : value list =
  let sub = samples target ~literals layouts in
  match ty with
  | Data ("int", []) ->
    let near n = [ Z.pred n; n; Z.succ n ] in
    let fits n = Z.geq n target.minimum && Z.leq n target.maximum in
    let all = List.concat_map near ([ Z.zero; target.minimum; target.maximum ] @ literals @ List.map Z.neg literals) in
    let nearest a b = compare (Z.abs a, Z.sign b) (Z.abs b, Z.sign a) in
    List.map (fun n -> Native.Integer n) (List.sort_uniq nearest (List.filter fits all))
  | Data ("char", []) ->
    let code n = Z.sign n >= 0 && Z.lt n (Z.of_int 256) in
    let codes = [ 0; 32; 97; 255 ] @ List.map Z.to_int (List.filter code literals) in
    List.map (fun c -> Native.Character (Char.chr c)) (List.sort_uniq compare codes)
  | ty when Fragment.array ty ->
    let items = sub (Fragment.element ty) in
    let count = List.length items in
    let array n first : value =
      let cell i = Z.of_int i, List.nth items ((first + (i * 5)) mod count) in
      Array { length = Z.of_int n; default = List.hd items; cells = List.init n cell } in
    array 0 0 :: List.concat_map (fun n -> List.init (min count 6) (array n)) [ 1; 2; 3 ]
  | ty ->
    match Layouts.fields layouts ty, Layouts.choices layouts ty with
    | Some types, _ ->
      let make parts = match ty with Tuple _ -> Native.Together parts | _ -> Record (List.combine (Layouts.labels layouts ty) parts) in
      List.map make (rows (List.map sub types))
    | None, Some constructors ->
      List.concat_map (fun (tag, types) -> List.map (build ty tag) (rows (List.map sub types))) constructors
    | None, None -> [ Boolean false; Boolean true ]

let limit = 800

(* All combinations if there are few of them. Otherwise half of the choice is among the first
   samples of each type, where a small integer is often a position in a small array. *)
let combinations columns =
  let choose columns limit =
    let total = List.fold_left (fun n column -> min 1_000_000 (n * List.length column)) 1 columns in
    let arrays = List.map Array.of_list columns in
    let nth k =
      let pick (k, row) column = k / Array.length column, column.(k mod Array.length column) :: row in
      List.rev (snd (List.fold_left pick (k, []) arrays)) in
    List.init (min total limit) (fun i -> nth (if total <= limit then i else i * 7919 mod total)) in
  if List.fold_left (fun n column -> min (limit + 1) (n * List.length column)) 1 columns <= limit then choose columns limit
  else choose (List.map (List.filteri (fun i _ -> i < 5)) columns) (limit / 2) @ choose columns (limit / 2)

let disagrees ~file (f : func) =
  Issue.raise_ ~file ~code:"V501" ~category:"tool" f.span
    "Vox read %s in a way that disagrees with the compiler's program. This is a mistake in Vox, and no proof was issued" f.name

(* Compare one function of a module. Its contract is another program, and is left out. *)
let compare_ ~file ~libraries ~layouts ~literals target functions (d : Resolved.definition) =
  let f = { d.func with rules = [] } in
  let agrees args position =
    let outcome, unsafe = Native.watched ~libraries ~layouts ~position target functions f args in
    match run ~layouts target d (List.map plain args) position with
    | value -> (not unsafe) && Result.map plain outcome = Ok value
    | exception Unsafe -> unsafe
    | exception Raised message -> (not unsafe) && outcome = Error (Native.Invalid_argument message) in
  let at args position = if not (agrees args position) then disagrees ~file f in
  let positions args =
    match d.body with
    | Entry _ | Map _ -> []
    | Compute _ | Fold _ | Search _ -> [ Z.zero ]
    | Each { array; _ } -> List.init (Z.to_int (length (List.assoc array (parameters ~layouts d args).locals))) Z.of_int in
  let inputs = combinations (List.map (samples target ~literals layouts) f.inputs) in
  List.iter (fun args -> List.iter (at args) (positions args)) inputs

let check ~file ~libraries ~layouts ~literals target functions =
  List.iter (fun (_, d) -> compare_ ~file ~libraries ~layouts ~literals target functions d) functions
