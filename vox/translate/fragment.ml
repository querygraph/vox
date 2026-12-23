(* Does a module compute with machine integers or arrays? Then it needs proofs that every
   operation is safe. Otherwise it is plain data, and AnTT can run it directly. *)
open Program

let rec exists_type test t =
  test t
  || match t with
  | Param _ | Capability _ -> false
  | Data (_, args) | Arrow args | Tuple args -> List.exists (exists_type test) args

let array = function Data ("iarray", _) -> true | _ -> false

let types f =
  let pattern p = List.map (fun p -> p.pattern_type) (inside p) in
  f.inputs @ [ f.output ] @ List.concat_map pattern f.params
  @ List.concat_map (fun c -> pattern c.pattern) (all_cases f)
  @ List.concat_map (fun e -> e.ty :: List.concat_map pattern (bound e)) (expressions f)

let mentions test f = List.exists (exists_type test) (types f)

(* A discarded addition is still an obligation. *)
let effects f =
  let unsafe e =
    match e.term with
    | Traverse _ | Raise _ | Smallest | Largest | Assert _ | Unreachable _ | Empty_option -> true
    | Primitive { name = "+" | "-" | "*" | "/" | "~-" | "Iarray.get" | "Iarray.length"; _ } -> true
    | _ -> false in
  mentions array f || List.exists unsafe (expressions f)

let option = function Data ("option", [ _ ]) -> true | _ -> false
let element = function Data ("iarray", [ t ]) -> t | t -> t

let scalar t = t = int || t = bool || match t with Param _ -> true | _ -> false
let value = function Data ("option", [ t ]) -> scalar t | t -> scalar t

let scalar_function f =
  (* A search returns an element, which can be an option itself. *)
  let item = match traversal f with Some { operation = Search First_item; _ } -> true | _ -> false in
  let result = match f.output with Data ("option", [ t ]) when array t || (item && option f.output) -> t | t -> t in
  (not f.recursive) && List.for_all (fun t -> value (element t)) (f.inputs @ [ result ])

let needs_machine f = effects f || (scalar_function f && mentions (fun t -> t = int || array t) f)
let guarded f = List.exists (fun c -> c.guard <> None) (all_cases f)

let uses_machine declarations =
  let fs = functions declarations in
  let scalar_only f = (not f.recursive) && List.for_all value (f.output :: f.inputs) && not (guarded f) in
  let data_effect d = List.exists (fun v -> List.exists (exists_type array) v.fields) d.variants in
  List.exists needs_machine fs
  || List.exists data_effect (data_types declarations)
  || (List.exists (fun f -> rule Requires f <> None) fs && data_types declarations = [] && List.for_all scalar_only fs)
