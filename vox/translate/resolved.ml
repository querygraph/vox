(* A function on machine integers, with its operations and calls resolved. The model and the
   proof search both read it, so they agree on what the program does and in what order.
   Only the branch that is taken is evaluated. *)
open Program

type step = Up | Down
type arithmetic = Plus | Minus
type comparison = Less | At_most | Equal

(* [source] is the expression as the author wrote it. An explanation of a failure runs that
   one, so that a mistake in resolving it cannot hide. *)
type expr = { node : node; source : Program.expr }

and node =
  | Var of int
  | Integer of Z.t
  | Boolean of bool
  | Limit of step  (* The largest integer is [Up], and the smallest is [Down]. *)
  | Step of { step : step; wraps : bool; operand : expr }  (* Add or subtract one. *)
  | Arithmetic of { op : arithmetic; wraps : bool; left : expr; right : expr }
  | Scale of { factor : Z.t; swapped : bool; operand : expr }  (* Swapped if the factor comes first. *)
  | Divide of expr * expr
  | Compare of comparison * expr * expr
  | Choose of expr * expr * expr
  | Optional of expr option
  | Match of { subject : expr; none : expr; payload : int option; some : expr; shared : expr option }
      (* [shared] is evaluated where a branch says [Otherwise], with the variables of the match. *)
  | Otherwise
  | Bind of int option * expr * expr
  | Length of expr
  | Read of expr * expr
  | Record of { record : data; base : expr option; fields : expr option list }
      (* A field without a value comes from [base], which is evaluated first. *)
  | Field of { record : data; index : int; base : expr }
  | Tag of string  (* A constructor of an enumeration. *)
  | Is of { tag : string; operand : expr }  (* Does the value have this constructor? *)
  | Assert of expr * expr
  | Unreachable of { missing_option : bool }
  | Succeed of expr  (* The outcome of a parallel callback, which can also fail. *)
  | Fail of string
  | Call of { callee : definition; types : ty list; guard : definition option; args : expr list; library : library option }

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
  | Var _ | Integer _ | Boolean _ | Tag _ | Limit _ | Otherwise | Unreachable _ | Optional None -> []
  | Step { operand; _ } | Scale { operand; _ } | Optional (Some operand) | Length operand
  | Is { operand; _ } -> [ operand ]
  | Arithmetic { left; right; _ } -> [ left; right ]
  | Divide (a, b) | Compare (_, a, b) | Bind (_, a, b) | Read (a, b) | Assert (a, b) -> [ a; b ]
  | Choose (a, b, c) -> [ a; b; c ]
  | Match { subject; none; some; shared; _ } -> [ subject; none; some ] @ Option.to_list shared
  | Record { base; fields; _ } -> Option.to_list base @ List.filter_map Fun.id fields
  | Field { base; _ } | Succeed base -> [ base ]
  | Fail _ -> []
  | Call { args; _ } -> args

let rec exists test e = test e || List.exists (exists test) (children e)

let slot p = match p.shape with Bind { slot; _ } -> Some slot | _ -> None

(* Multiply by a constant with additions only, from its highest bit down. The partial
   results lie between zero and the answer, so they fit if the answer does. *)
let scale ~zero ~plus ~minus factor x =
  if Z.sign factor = 0 then zero
  else begin
    let unit_ = if Z.sign factor < 0 then minus zero x else x in
    let size = Z.abs factor in
    let rec go bit value =
      if bit < 0 then value
      else
        let twice = plus value value in
        go (bit - 1) (if Z.testbit size bit then plus twice unit_ else twice) in
    go (Z.numbits size - 2) unit_
  end

let fails body = List.exists (exists (fun e -> match e.node with Fail _ -> true | _ -> false)) (parts body)
