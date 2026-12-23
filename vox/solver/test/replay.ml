(* Compare the solver with recorded answers, and time it. *)
open Vox_solver
module J = Yojson.Safe.Util

let integer j = Z.of_string (J.to_string j)
let pair f g j = match J.to_list j with [ a; b ] -> f a, g b | _ -> failwith "expected a pair"

type case = { unknowns : int; sizes : int list option; bounds : Linear.bound array; expected : Linear.answer }

let case j =
  let bound j =
    let constant, terms = pair integer (fun t -> List.map (pair J.to_int integer) (J.to_list t)) j in
    { Linear.constant; terms } in
  let expected : Linear.answer =
    match J.member "weights" j, J.member "point" j with
    | `Null, `Null -> Unknown
    | `Null, point -> Point (Array.of_list (List.map integer (J.to_list point)))
    | weights, _ -> Contradiction (List.map (pair J.to_int integer) (J.to_list weights)) in
  { unknowns = J.to_int (J.member "unknowns" j);
    sizes = J.to_option (fun s -> List.map J.to_int (J.to_list s)) (J.member "sizes" j);
    bounds = Array.of_list (List.map bound (J.to_list (J.member "bounds" j))); expected }

let same (a : Linear.answer) (b : Linear.answer) =
  match a, b with
  | Contradiction a, Contradiction b -> List.equal (fun (i, m) (j, n) -> i = j && Z.equal m n) a b
  | Point a, Point b -> Array.length a = Array.length b && Array.for_all2 Z.equal a b
  | Unknown, Unknown -> true
  | _ -> false

let () =
  let cases = Yojson.Safe.from_file Sys.argv.(1) |> J.to_list |> List.map case in
  let start = Unix.gettimeofday () in
  let answers = List.map (fun c -> Linear.search ~unknowns:c.unknowns ?sizes:c.sizes c.bounds) cases in
  let seconds = Unix.gettimeofday () -. start in
  let wrong = List.filteri (fun _ (c, a) -> not (same c.expected a)) (List.combine cases answers) in
  Printf.printf "%d systems, %d different, %.3f s\n" (List.length cases) (List.length wrong) seconds;
  if wrong <> [] then exit 1
