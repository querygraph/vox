(* Put types in place of type parameters, and find the types that a call puts there. *)
open Program

let rec apply types = function
  | Param i -> List.nth types i
  | Data (name, parts) -> Data (name, List.map (apply types) parts)
  | Tuple parts -> Tuple (List.map (apply types) parts)
  | Arrow parts -> Arrow (List.map (apply types) parts)
  | Capability _ as t -> t

(* The arguments for [arity] type parameters that make each template equal to its type. *)
let matching ?(admissible = fun _ -> true) ~arity templates types =
  let rec matches found template actual =
    match found, template, actual with
    | None, _, _ -> None
    | _, Param _, _ when not (admissible actual) -> None
    | Some known, Param i, _ ->
      (match List.assoc_opt i known with
       | None -> Some ((i, actual) :: known)
       | Some other -> if other = actual then found else None)
    | _, Data (a, xs), Data (b, ys) when a = b -> all found xs ys
    | _, Tuple xs, Tuple ys | _, Arrow xs, Arrow ys -> all found xs ys
    | _, Capability a, Capability b when a = b -> found
    | _ -> None
  and all found xs ys =
    if List.compare_lengths xs ys = 0 then List.fold_left2 matches found xs ys else None in
  match all (Some []) templates types with
  | Some found when List.length found = arity && List.for_all (fun (i, _) -> i < arity) found ->
    Some (List.init arity (fun i -> List.assoc i found))
  | _ -> None

(* The type arguments that make a function's type equal to the one at a call. *)
let arguments ?admissible f inputs output =
  matching ?admissible ~arity:f.arity (f.inputs @ [ f.output ]) (inputs @ [ output ])

(* A predicate can have type parameters of its own. *)
let test (f : func) inputs =
  match arguments f inputs bool with
  | Some types -> types
  | None -> failwith ("inconsistent predicate " ^ f.name)
