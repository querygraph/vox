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
  | Assert of expr * expr
  | Unreachable of { missing_option : bool }
  | Call of { callee : definition; types : ty list; guard : definition option; args : expr list }

(* A checked function. The rules of [func] name definitions that come before it. *)
and definition = {
  func : func;
  body : expr;
  linear : bool;  (* Its proof needs sums, beyond steps of one. *)
}

let ty e = e.source.ty

let children e =
  match e.node with
  | Var _ | Integer _ | Boolean _ | Limit _ | Otherwise | Unreachable _ | Optional None -> []
  | Step { operand; _ } | Scale { operand; _ } | Optional (Some operand) | Length operand -> [ operand ]
  | Arithmetic { left; right; _ } -> [ left; right ]
  | Divide (a, b) | Compare (_, a, b) | Bind (_, a, b) | Read (a, b) | Assert (a, b) -> [ a; b ]
  | Choose (a, b, c) -> [ a; b; c ]
  | Match { subject; none; some; shared; _ } -> [ subject; none; some ] @ Option.to_list shared
  | Record { base; fields; _ } -> Option.to_list base @ List.filter_map Fun.id fields
  | Field { base; _ } -> [ base ]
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
