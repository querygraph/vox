(* Do the cases of a function say the same as its body? The model for the kernels is written from
   the cases, and the proof follows the body, so a mistake in the cases could go unnoticed. [Meaning]
   only runs the body, and an input where they differ can be rare. This check needs no inputs: in
   every case, it follows the matches that the case decides, and compares what is left. *)
open Resolved

(* What a case knows about a variable: it is this part of an argument, which can have a constructor. *)
type value = { path : int list; built : (string * value list) option }

let rec value path (shape : shape) =
  let part i shape = value (i :: path) shape in
  { path; built = Option.map (fun (tag, parts) -> tag, List.mapi part parts) shape.made }

let name slot value env = Option.fold ~none:env ~some:(fun slot -> (slot, value) :: env) slot

(* The names that the case itself gives to the parts. *)
let rec names (shape : shape) value env =
  let env = name shape.slot value env in
  match shape.made, value.built with
  | Some (_, shapes), Some (_, values) -> List.fold_left2 (fun env shape value -> names shape value env) env shapes values
  | _ -> env

let known env e = match e.node with Var slot -> List.assoc_opt slot env | _ -> None

let rec follow env e =
  match e.node with
  | Switch { subject; arms } ->
    (match known env subject with
     | Some { built = Some (tag, values); _ } ->
       let _, slots, body = List.find (fun (other, _, _) -> other = tag) arms in
       follow (List.fold_left2 (fun env slot value -> name slot value env) env slots values) body
     | _ -> env, e)
  | _ -> env, e

(* Is [e] this value, under its name or built again from its parts? *)
let rec is env value e =
  match e.node, value.built with
  | Var _, _ -> Option.fold ~none:false ~some:(fun other -> other.path = value.path) (known env e)
  | Make (tag, parts), Some (other, values) -> tag = other && List.compare_lengths parts values = 0 && List.for_all2 (is env) values parts
  | _ -> false

(* The same operation, whatever its operands are. *)
let alike a b =
  match a.node, b.node with
  | Call a, Call b -> a.callee == b.callee && a.types = b.types && Option.equal ( == ) a.guard b.guard && Option.equal ( == ) a.library b.library
  | Again a, Again b -> a.callee = b.callee && Option.equal ( == ) a.guard b.guard
  | (Call _ | Again _), _ | _, (Call _ | Again _) -> false
  | _ ->
    let nothing _ = { a with node = Boolean true } in
    compare (map nothing a).node (map nothing b).node = 0

let rec same (env, a) (env', b) =
  let env, a = follow env a and env', b = follow env' b in
  match known env' b with
  | Some value -> is env value a
  | None ->
    known env a = None && alike a b
    && List.compare_lengths (children a) (children b) = 0
    && List.for_all2 (fun a b -> same (env, a) (env', b)) (children a) (children b)

let faithful (d : definition) =
  match d.structure, d.body with
  | None, _ -> true
  | Some { places; cases }, Compute body ->
    let case (shapes, own) =
      let values = List.mapi (fun i shape -> value [ i ] shape) shapes in
      let env = List.fold_left2 (fun env place value -> name (slot (List.nth d.func.params place)) value env) [] places values in
      same (env, body) (List.fold_left2 (fun env shape value -> names shape value env) [] shapes values, own) in
    List.for_all case cases
  | Some _, _ -> false
