(* The type arguments that make a function's type equal to the one at a call. *)
open Program

let arguments ?(admissible = fun _ -> true) f inputs output =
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
  match all (Some []) (f.inputs @ [ f.output ]) (inputs @ [ output ]) with
  | Some found when List.length found = f.arity && List.for_all (fun (i, _) -> i < f.arity) found ->
    Some (List.init f.arity (fun i -> List.assoc i found))
  | _ -> None
