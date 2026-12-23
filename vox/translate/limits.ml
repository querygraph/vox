(* Use what this machine's limits are, but only when a proof needs it. *)

(* A target can have more room than the general statement assumes. One extra inequality
   between two limits is enough, because their distance is fixed. Choose the smallest. *)
let refine order anchors missing =
  let distance a b = Order.distance order a b in
  let candidates (x, u) (y, v) =
    (* The distance between the smallest and the largest integer is not itself an integer. *)
    let within distance = Z.leq u (Z.add v (Z.of_int distance)) in
    let clash =
      match distance y x with
      (* The path says y <= x + cost, but on this machine x <= y - (cost + 1). *)
      | Some cost when within (-cost - 1) -> [ abs (cost + 1), x, y, -cost - 1 ]
      | _ -> [] in
    let bridge =
      match missing with
      | None -> []
      | Some ((a : Term.t), (b : Term.t)) ->
        match distance a.base x, distance y b.base with
        | Some before, Some after ->
          let need = Term.offset b - Term.offset a - before - after in
          if within need then [ abs need, x, y, need ] else []
        | _ -> [] in
    clash @ bridge in
  let from ((x, _) as limit) =
    List.concat_map (fun ((y, _) as other) -> if x = y then [] else candidates limit other) anchors in
  match List.sort compare (List.concat_map from anchors) with
  | [] -> None
  | (_, x, y, weight) :: _ ->
    Some (Term.shift (max (-weight) 0) (Term.atom x), Term.shift (max weight 0) (Term.atom y))

(* Suggest a numeric bound for a value. It has to be proved before use. The machine limits
   stay out of it, so that the proof still holds on other machines. *)
let endpoint order anchors term ~upper =
  let known = List.filter (fun (name, _) -> not (List.mem_assoc name Digits.limits)) anchors in
  let bound (x, weight) =
    let larger = upper = (weight > 0) in
    let from (name, number) =
      let a, b = if larger then x, name else name, x in
      Option.map (fun d -> if larger then Z.add number (Z.of_int d) else Z.sub number (Z.of_int d))
        (Order.distance order a b) in
    match List.filter_map from known with
    | [] -> None
    | first :: rest -> Some (Z.mul (Z.of_int weight) (List.fold_left (if larger then Z.min else Z.max) first rest)) in
  let constant, atoms = Term.linear term in
  let add total atom = match total, bound atom with Some a, Some b -> Some (Z.add a b) | _ -> None in
  List.fold_left add (Some (Z.of_int constant)) atoms
