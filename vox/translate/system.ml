(* Inequalities between terms, as bounds for the solver. Each unknown gets a number. *)
open Vox_solver

type t = { names : string list;  (* The unknown at each number. *) bounds : Linear.bound array }

(* Unknowns are numbered as they appear, after those in [first]. A name with a known value
   isn't an unknown. Each fact says that right - left is at least zero. Each of [zeros] is a
   sum of terms with weights that is exactly zero. *)
let make ?(first = []) ?(zeros = []) anchors (facts : Order.fact list) =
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
  let bound sum : Linear.bound =
    let add_term (constant, terms) (scale, term) =
      let k, atoms = Term.linear term in
      let add (constant, terms) (x, weight) =
        let weight = Z.mul scale (Z.of_int weight) in
        match List.assoc_opt x anchors with
        | Some value -> Z.add constant (Z.mul weight value), terms
        | None ->
          let already = Option.value (List.assoc_opt (number x) terms) ~default:Z.zero in
          constant, (number x, Z.add already weight) :: List.remove_assoc (number x) terms
      in
      List.fold_left add (Z.add constant (Z.mul scale (Z.of_int k)), terms) atoms
    in
    let constant, terms = List.fold_left add_term (Z.zero, []) sum in
    { constant; terms }
  in
  let opposite sum = List.map (fun (scale, term) -> Z.neg scale, term) sum in
  let fact ({ left; right; _ } : Order.fact) = [ Z.one, right; Z.minus_one, left ] in
  let sums = List.map fact facts @ List.concat_map (fun sum -> [ sum; opposite sum ]) zeros in
  let bounds = Array.of_list (List.map bound sums) in
  { names = List.rev !names; bounds }
