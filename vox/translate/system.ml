(* Inequalities between terms, as bounds for the solver. Each unknown gets a number. *)
open Vox_solver

type t = { names : string list;  (* The unknown at each number. *) bounds : Linear.bound array }

(* Unknowns are numbered as they appear, after those in [first]. A name with a known value
   isn't an unknown. Each fact says that right - left is at least zero. *)
let make ?(first = []) anchors (facts : Order.fact list) =
  let numbers = Hashtbl.create 16 and names = ref [] in
  let number x =
    match Hashtbl.find_opt numbers x with
    | Some i -> i
    | None ->
      let i = Hashtbl.length numbers in
      Hashtbl.add numbers x i;
      names := x :: !names;
      i
  in
  List.iter (fun x -> ignore (number x)) first;
  let bound ({ left; right; _ } : Order.fact) : Linear.bound =
    let side sign term (constant, terms) =
      let k, atoms = Term.linear term in
      let add (constant, terms) (x, weight) =
        let weight = sign * weight in
        match List.assoc_opt x anchors with
        | Some value -> Z.add constant (Z.mul (Z.of_int weight) value), terms
        | None ->
          let already = Option.value (List.assoc_opt (number x) terms) ~default:0 in
          constant, (number x, already + weight) :: List.remove_assoc (number x) terms
      in
      List.fold_left add (Z.add constant (Z.of_int (sign * k)), terms) atoms
    in
    let constant, terms = side 1 right (Z.zero, []) |> side (-1) left in
    { constant; terms = List.map (fun (x, k) -> x, Z.of_int k) terms }
  in
  let bounds = Array.of_list (List.map bound facts) in
  { names = List.rev !names; bounds }
