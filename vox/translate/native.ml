(* Run a function as the compiled program would, and note everything that goes wrong.

   This reads the compiler's typed program directly. It does not use the resolved form or
   the branches of the proof search, so it can confirm or reject what they suggest. *)
open Program

type value =
  | Integer of Z.t
  | Boolean of bool
  | Optional of value option
  | Record of (string * value) list
  | Array of { length : Z.t; default : value; cells : (Z.t * value) list }
      (* Only the cells that differ from [default] are listed. *)

type fault =
  | Overflow of { operator : string; operands : Z.t list; wrapped : Z.t }
  | Division_by_zero of Z.t
  | Bounds of { index : Z.t; length : Z.t }
  | Missing_option
  | False_assertion
  | Broken_requirement of { callee : string; predicate : string; arguments : value list }
  | Broken_promise of { predicate : string; arguments : value list }
  | False_property

exception Stopped  (* The program raises an exception here. *)

type run = {
  records : data list;
  target : Target.t;
  functions : (string * Resolved.definition) list;
  mutable faults : (expr * fault) list;  (* The latest first. *)
}

let integer = function Integer n -> n | _ -> invalid_arg "expected an integer"
let boolean = function Boolean b -> b | _ -> invalid_arg "expected a Boolean"
let note run e fault = run.faults <- (e, fault) :: run.faults

let assign p value env = match p.shape with Bind { slot; _ } -> (slot, value) :: env | _ -> env

let rec call run (f : func) arguments =
  match f.body with
  | Expression body -> eval run (List.fold_left2 (fun env p v -> assign p v env) [] f.params arguments) body
  | Function_cases _ -> invalid_arg "expected a resolved function"

and holds run predicate arguments = boolean (call run (List.assoc predicate run.functions).func arguments)

and eval run env (e : expr) =
  let sub = eval run env in
  let stop fault = note run e fault; raise Stopped in
  match e.term with
  | Var slot -> List.assoc slot env
  | Integer n -> Integer n
  | Smallest -> Integer run.target.minimum
  | Largest -> Integer run.target.maximum
  | Make ({ family = "bool"; tag }, _) -> Boolean (tag = "true")
  | Make ({ family = "option"; _ }, args) -> Optional (match args with [] -> None | a :: _ -> Some (sub a))
  | Let (p, value, body) -> eval run (assign p (sub value) env) body
  | If (test, yes, no) -> sub (if boolean (sub test) then yes else no)
  | Match (subject, cases) ->
    let subject = match sub subject with Optional v -> v | _ -> invalid_arg "expected an option" in
    let rec choose = function
      | [] -> invalid_arg "missing option branch"
      | c :: rest ->
        let bound =
          match c.pattern.shape, subject with
          | Any, _ | Case { parts = []; _ }, None -> Some env
          | Case { parts = [ p ]; _ }, Some v -> Some (assign p v env)
          | _ -> None in
        let admits env = match c.guard with None -> true | Some g -> boolean (eval run env g) in
        match bound with
        | Some env when admits env -> eval run env c.body
        | _ -> choose rest in
    choose cases
  | Record { base; fields; _ } ->
    let kept = match Option.map sub base with Some (Record kept) -> kept | _ -> [] in
    let labels = match Records.find run.records e.ty with Some d -> Records.labels d | None -> invalid_arg "Native.eval" in
    let field label value = label, match value with Some v -> sub v | None -> List.assoc label kept in
    Record (List.map2 field labels fields)
  | Field { base; label; _ } ->
    (match sub base with Record fields -> List.assoc label fields | _ -> invalid_arg "expected a record")
  | Assert { test; body; _ } -> if boolean (sub test) then sub body else stop False_assertion
  | Unreachable _ -> stop False_assertion
  | Empty_option -> stop Missing_option
  | Call (name, args) ->
    let arguments = List.map sub args in
    let f = (List.assoc name run.functions).func in
    let check r =
      if not (holds run r.predicate arguments) then
        note run e (Broken_requirement { callee = name; predicate = r.predicate; arguments }) in
    Option.iter check (rule Requires f);
    call run f arguments
  | Primitive { name = "&&"; args = [ a; b ]; _ } -> if boolean (sub a) then sub b else Boolean false
  | Primitive { name = "||"; args = [ a; b ]; _ } -> if boolean (sub a) then Boolean true else sub b
  | Primitive { name; args; wraps; _ } ->
    let args = List.map sub args in
    primitive run e name ~wraps args
  | _ -> invalid_arg "Native.eval"

and primitive run e name ~wraps args =
  let stop fault = note run e fault; raise Stopped in
  let arithmetic exact =
    let { Target.minimum; maximum; _ } = run.target in
    let size = Z.succ (Z.sub maximum minimum) in
    let wrapped = Z.add minimum (Z.erem (Z.sub exact minimum) size) in
    if not (Z.equal wrapped exact || wraps) then
      note run e (Overflow { operator = name; operands = List.map integer args; wrapped });
    Integer wrapped in
  match name, args with
  | "not", [ Boolean b ] -> Boolean (not b)
  | "~-", [ Integer a ] -> arithmetic (Z.neg a)
  | "+", [ Integer a; Integer b ] -> arithmetic (Z.add a b)
  | "-", [ Integer a; Integer b ] -> arithmetic (Z.sub a b)
  | "*", [ Integer a; Integer b ] -> arithmetic (Z.mul a b)
  | "/", [ Integer a; Integer b ] -> if Z.sign b = 0 then stop (Division_by_zero a) else arithmetic (Z.div a b)
  | "Iarray.length", [ Array { length; _ } ] -> Integer length
  | "Iarray.get", [ Array { length; default; cells }; Integer index ] ->
    if Z.sign index < 0 || Z.geq index length then stop (Bounds { index; length })
    else Option.value (List.assoc_opt index cells) ~default
  | "=", [ Boolean a; Boolean b ] -> Boolean (a = b)
  | _, [ Integer a; Integer b ] ->
    let order = Z.compare a b in
    Boolean (match name with
      | "=" -> order = 0 | "<>" -> order <> 0 | "<" -> order < 0 | ">" -> order > 0
      | "<=" -> order <= 0 | ">=" -> order >= 0 | _ -> invalid_arg "Native.primitive")
  | _ -> invalid_arg "Native.primitive"

(* Everything that goes wrong for these arguments, in order. [None] if the function doesn't
   accept them. *)
let faults ~records target functions (f : func) arguments =
  let run = { records; target; functions; faults = [] } in
  let body = match f.body with Expression e -> e | Function_cases _ -> invalid_arg "Native.faults" in
  let accepted () =
    match rule Requires f with None -> true | Some r -> holds run r.predicate arguments in
  let check () =
    let result = call run f arguments in
    let promise r =
      let arguments = arguments @ [ result ] in
      if not (holds run r.predicate arguments) then note run body (Broken_promise { predicate = r.predicate; arguments }) in
    Option.iter promise (rule Ensures f);
    if f.check <> None && result = Boolean false then note run body False_property in
  match if accepted () then (check (); true) else false with
  | true | exception Stopped -> Some (List.rev run.faults)
  | false -> None
