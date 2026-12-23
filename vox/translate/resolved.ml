(* A function on machine integers, with its operations and calls resolved. The model and the
   proof search both read it, so they agree on what the program does and in what order.
   Only the branch that is taken is evaluated. *)
open Program

type step = Up | Down
type arithmetic = Plus | Minus
type comparison = Less | At_most | Equal
type division = Quotient | Remainder

(* [source] is the expression as the author wrote it. An explanation of a failure runs that
   one, so that a mistake in resolving it cannot hide. *)
type expr = { node : node; source : Program.expr }

and node =
  | Var of int
  | Integer of Z.t
  | Text of string
  | Boolean of bool
  | Limit of step  (* The largest integer is [Up], and the smallest is [Down]. *)
  | Step of { step : step; wraps : bool; operand : expr }  (* Add or subtract one. *)
  | Arithmetic of { op : arithmetic; wraps : bool; left : expr; right : expr }
  | Scale of { factor : Z.t; swapped : bool; operand : expr }  (* Swapped if the factor comes first. *)
  | Multiply of expr * expr  (* Neither side is a constant. *)
  | Divide of { part : division; left : expr; right : expr }
  | Compare of comparison * expr * expr
  | Choose of expr * expr * expr
  | Make of string * expr list  (* A constructor with its parts. That of a tuple has no name. *)
  | Switch of { subject : expr; arms : (string * int option list * expr) list }
      (* One arm for each constructor, which can name its parts. *)
  | Share of { label : int; default : expr; body : expr }
      (* [default] is evaluated where [body] says [Otherwise], with the variables from here. *)
  | Otherwise of int
  | Bind of int option * expr * expr
  | Length of expr
  | Read of expr * expr
  | Record of { tag : string; base : expr option; fields : expr option list }
      (* A field without a value comes from [base], which is evaluated first. *)
  | Field of { index : int; base : expr }  (* A part of a record or a tuple. *)
  | Is of { tag : string; operand : expr }  (* Does the value have this constructor? *)
  | Assert of expr * expr
  | Unreachable of string  (* What would have to be shown to get past it. *)
  | Succeed of expr  (* The outcome of a parallel callback, which can also fail. *)
  | Fail of string
  | Call of { callee : definition; types : ty list; guard : definition option; args : expr list; library : library option }
  | Again of { guard : definition option; args : expr list }  (* The function calls itself. *)

(* A checked function. The rules of [func] name definitions that come before it. *)
and definition = {
  func : func;
  source : Program.expr;
  body : body;
  linear : bool;  (* Its proof needs sums, beyond steps of one. *)
  given : promise list;  (* The functions of libraries that it takes as arguments. *)
  context : promise list;  (* Those that its theorem mentions as well. *)
}

(* A library's function that its callers know only by its rule. The rule can mention functions
   of libraries further down. *)
and promise = { unit_name : string; promised : string; needs : promise list }

and library = {
  library : string;  (* The name of its compilation unit. *)
  file : string;
  target : Target.t;
  definitions : (string * definition) list;  (* In the order of the source. *)
  below : library list;  (* The libraries that it uses itself. *)
  hides : bool;  (* It has machine arithmetic, so functions with a rule keep their bodies private. *)
}

(* A plain data function, here or in a library, that a worker uses without looking inside. *)
and mapped = { func : Program.func; types : ty list; imported : bool }

and body =
  | Compute of expr
  | Each of { array : int; index : int option; item : expr }  (* One result for every position of [array]. *)
  | Map of { array : int; mapped : mapped }
      (* A parallel worker that applies a plain data function to every element. *)
  | Fold of { array : int; seed : expr; index : int; accumulator : int; step : expr }
  | Search of { search : search; array : int; index : int; test : expr }
  | Entry of { validator : definition; worker : definition; call : Program.expr }
      (* Run the worker on inputs that the validator accepts. *)

let ty e = e.source.ty

(* The expressions that a function evaluates itself. *)
let parts = function
  | Compute e | Each { item = e; _ } | Search { test = e; _ } -> [ e ]
  | Fold { seed; step; _ } -> [ seed; step ]
  | Entry _ | Map _ -> []

let loops = function Compute _ -> false | Each _ | Map _ | Fold _ | Search _ | Entry _ -> true

let children e =
  match e.node with
  | Var _ | Integer _ | Text _ | Boolean _ | Limit _ | Otherwise _ | Unreachable _ -> []
  | Step { operand; _ } | Scale { operand; _ } | Length operand
  | Is { operand; _ } -> [ operand ]
  | Arithmetic { left; right; _ } -> [ left; right ]
  | Divide { left = a; right = b; _ } | Multiply (a, b) | Compare (_, a, b) | Bind (_, a, b) | Read (a, b) | Assert (a, b) -> [ a; b ]
  | Choose (a, b, c) -> [ a; b; c ]
  | Make (_, parts) -> parts
  | Switch { subject; arms } -> subject :: List.map (fun (_, _, body) -> body) arms
  | Share { default; body; _ } -> [ default; body ]
  | Record { base; fields; _ } -> Option.to_list base @ List.filter_map Fun.id fields
  | Field { base; _ } | Succeed base -> [ base ]
  | Fail _ -> []
  | Call { args; _ } | Again { args; _ } -> args

let rec exists test e = test e || List.exists (exists test) (children e)

(* Name a value, unless the name is the subject of the first choice and has no other use. *)
let name slot value body =
  let rec uses e = (match e.node with Var other when other = slot -> 1 | _ -> 0) + List.fold_left (fun n e -> n + uses e) 0 (children e) in
  let is e = e.node = Var slot in
  let rec first e =
    match e.node with
    | Switch s when is s.subject -> Some { e with node = Switch { s with subject = value } }
    | Choose (test, yes, no) when is test -> Some { e with node = Choose (value, yes, no) }
    | Share s -> Option.map (fun body -> { e with node = Share { s with body } }) (first s.body)
    | _ -> None in
  match if uses body = 1 then first body else None with
  | Some body -> body
  | None -> { body with node = Bind (Some slot, value, body) }

(* Does it need the library's part about options? *)
let options e =
  exists (fun e -> match e.node with Share _ -> true | _ -> Fragment.exists_type Fragment.option (ty e)) e

let slot p = match p.shape with Bind { slot; _ } -> Some slot | _ -> None

(* Multiply by a constant with additions only, from its highest bit down. The partial
   results lie between zero and the answer, so they fit if the answer does. *)
let multiple ~known ~plus factor x =
  let sum n a b = match known n with Some value -> value | None -> plus n a b in
  let rec go bit n value =
    if bit < 0 then value
    else
      let twice = Z.add n n in
      let value = sum twice value value in
      if Z.testbit factor bit then go (bit - 1) (Z.succ twice) (sum (Z.succ twice) value x) else go (bit - 1) twice value in
  go (Z.numbits factor - 2) Z.one x

let scale ~zero ~plus ~minus factor x =
  if Z.sign factor = 0 then zero
  else multiple ~known:(fun _ -> None) ~plus:(fun _ -> plus) (Z.abs factor) (if Z.sign factor < 0 then minus zero x else x)

let fails body = List.exists (exists (fun e -> match e.node with Fail _ -> true | _ -> false)) (parts body)

(* A function that first matches on one of its arguments, and passes a part of it to every call of
   itself, can be defined by cases on that argument. *)
type structure = { place : int; slot : int; cases : (string * int option list * expr) list }

let rec opened e =
  match e.node with
  | Switch { subject = { node = Var slot; _ }; arms } -> Some (slot, arms)
  | Share s ->
    let share (tag, slots, body) = tag, slots, { e with node = Share { s with body } } in
    Option.map (fun (slot, arms) -> slot, List.map share arms) (opened s.body)
  | _ -> None

let structure (d : definition) =
  let rec closer place slots e =
    (match e.node with
     | Again { args; _ } -> (match (List.nth args place).node with Var x -> List.mem (Some x) slots | _ -> false)
     | _ -> true)
    && List.for_all (closer place slots) (children e) in
  match d.body with
  | Compute e when d.func.recursive ->
    let of_ (slot, arms) =
      match List.find_index (fun p -> Option.equal Int.equal (match p.shape with Bind { slot; _ } -> Some slot | _ -> None) (Some slot)) d.func.params with
      | Some place when List.for_all (fun (_, slots, body) -> closer place slots body) arms -> Some { place; slot; cases = arms }
      | _ -> None in
    Option.bind (opened e) of_
  | _ -> None
