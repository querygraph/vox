(* Say why a proof failed: with an example that breaks the program, or with what is missing. *)
open Program

let rec show (target : Target.t) : Native.value -> string = function
  | Boolean b -> string_of_bool b
  | Record fields ->
    Printf.sprintf "{ %s }" (String.concat "; " (List.map (fun (label, v) -> label ^ " = " ^ show target v) fields))
  | Optional None -> "None"
  | Optional (Some v) -> Printf.sprintf "Some (%s)" (show target v)
  | Integer n when Z.equal n target.maximum -> "max_int"
  | Integer n when Z.equal n target.minimum -> "min_int"
  | Integer n when Z.equal n (Z.neg target.maximum) -> "(-max_int)"
  | Integer n -> Z.to_string n
  | Array { length; _ } when Z.sign length = 0 -> "[: :]"
  | Array { length; default; cells } when Z.leq length (Z.of_int 8) ->
    let cell i = show target (Option.value (List.assoc_opt (Z.of_int i) cells) ~default) in
    Printf.sprintf "[: %s :]" (String.concat "; " (List.init (Z.to_int length) cell))
  | Array { length; default; cells } ->
    let cell (i, v) = Printf.sprintf "%s = %s" (Z.to_string i) (show target v) in
    let parts = [ "length " ^ Z.to_string length; "default " ^ show target default ] @ List.map cell cells in
    Printf.sprintf "iarray(%s)" (String.concat ", " parts)

let problem target (fault : Native.fault) =
  let number n = show target (Integer n) in
  let test predicate arguments = Printf.sprintf "%s(%s)" predicate (String.concat ", " (List.map (show target) arguments)) in
  match fault with
  | Overflow { operands = [ a ]; wrapped; _ } -> Printf.sprintf "-(%s) wraps to %s" (number a) (number wrapped)
  | Overflow { operator; operands; wrapped } ->
    let left, right = match operands with [ a; b ] -> number a, number b | _ -> invalid_arg "Explain.problem" in
    let right = if String.starts_with ~prefix:"-" right then "(" ^ right ^ ")" else right in
    Printf.sprintf "%s %s %s wraps to %s" left operator right (number wrapped)
  | Division_by_zero left -> Printf.sprintf "dividing %s by zero raises Division_by_zero" (Z.to_string left)
  | Bounds { index; length } ->
    Printf.sprintf "index %s is outside an array of length %s" (Z.to_string index) (Z.to_string length)
  | Missing_option -> "Option.get receives None"
  | False_assertion -> "the assertion is false"
  | Broken_requirement { callee; predicate; arguments } ->
    Printf.sprintf "the call to %s requires %s" callee (test predicate arguments)
  | Broken_promise { predicate; arguments } -> "the result violates " ^ test predicate arguments
  | False_property -> "the checked property returns false"

(* [at] is the expression whose safety, or whose result, could not be proved. *)
let failure ~file ~records target functions (goal : Goal.t) arguments path missing ~at reason =
  let f = goal.func in
  let span = match at.term with Assert { check; _ } | Unreachable { check; _ } -> check | _ -> at.span in
  let confirmed inputs =
    let faults = Option.value (Native.faults ~records target functions f inputs) ~default:[] in
    Option.map (fun (_, fault) -> inputs, fault) (List.find_opt (fun (e, _) -> e == at) faults) in
  match Option.bind (Example.inputs target goal arguments path missing) confirmed with
  | Some (inputs, fault) ->
    let name i p = match p.shape with Bind { name; _ } -> name | _ -> Printf.sprintf "arg%d" (i + 1) in
    let binding (i, p) v = Printf.sprintf "%s = %s" (name i p) (show target v) in
    let bindings = List.map2 binding (List.mapi (fun i p -> i, p) f.params) inputs in
    Issue.raise_ ~file ~code:"V110" ~category:"counterexample" span "%s with %s fails because %s." f.name
      (String.concat ", " bindings) (problem target fault)
  | None ->
    let help = if f.public then Printf.sprintf " Use vox model %s --goal %s for a template." file f.name else "" in
    Issue.raise_ ~file ~code:"V302" ~category:"proof" span "%s needs a proof of %s.%s" f.name reason help
