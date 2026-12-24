(* Suggest inputs that take a failed path and break what could not be proved there.

   This is only a suggestion. Whoever asks has to run the function on it. *)
open Vox_solver
open Program
module Names = Map.Make (String)

let evaluate values term =
  let constant, atoms = Term.linear term in
  List.fold_left (fun sum (x, weight) -> Z.add sum (Z.mul (Z.of_int weight) (Names.find x values))) (Z.of_int constant) atoms

(* The least distance from zero to every name. Each edge [x, y, k] says x <= y + k. Nothing if the
   edges disagree, or if they don't reach every name. *)
let distances edges =
  let names = List.sort_uniq compare (List.concat_map (fun (x, y, _) -> [ x; y ]) edges) in
  let relax (best, changed) (x, y, k) =
    match Names.find_opt x best with
    | None -> best, changed
    | Some d ->
      let d = Z.add d k in
      match Names.find_opt y best with
      | Some known when Z.leq known d -> best, changed
      | _ -> Names.add y d best, true in
  let rec settle rounds best =
    if rounds = 0 then None
    else
      match List.fold_left relax (best, false) edges with
      | best, false -> if Names.cardinal best = List.length names then Some best else None
      | best, true -> settle (rounds - 1) best in
  settle (List.length names) (Names.singleton Term.origin Z.zero)

(* Without sums, every fact compares two names. Fix the variables one after another, each as
   close to zero as the others allow. Lengths come first, so that arrays stay short. *)
let by_distance (target : Target.t) (facts : Order.fact list) variables =
  let ( let* ) = Option.bind in
  let edge (f : Order.fact) = f.left.base, f.right.base, Z.of_int (Term.offset f.right - Term.offset f.left) in
  let fix x n edges = edges @ [ x, Term.origin, n; Term.origin, x, Z.neg n ] in
  let choose edges x =
    let* edges = edges in
    let* lower = distances edges in
    let* upper = distances (List.map (fun (a, y, k) -> y, a, k) edges) in
    let* least = Names.find_opt x lower in
    let* most = Names.find_opt x upper in
    Some (fix x (Z.max (Z.neg least) (Z.min Z.zero most)) edges) in
  let edges =
    List.map edge facts |> fix Target.low target.minimum |> fix Target.high target.maximum
    |> fix Target.cap target.array_limit in
  let* edges = List.fold_left choose (Some edges) variables in
  Option.map (Names.map Z.neg) (distances edges)

let by_solver ~zeros anchors facts variables lengths =
  let { System.names; bounds } = System.make ~first:(List.rev variables) ~zeros anchors facts in
  let number x = Option.get (List.find_index (( = ) x) names) in
  match Linear.search ~unknowns:(List.length names) ~sizes:(List.map number lengths) bounds with
  | Contradiction _ | Unknown -> None
  | Point point ->
    let known = Names.of_seq (List.to_seq anchors) in
    Some (List.fold_left (fun values (i, x) -> Names.add x point.(i) values) known (List.mapi (fun i x -> i, x) names))

(* The solver takes [a * b] for any integer. Once one side of each product has a value, the
   solver knows all of them. Try likely values: [literals] and small ones. *)
let fixed ~literals (path : Path.t) =
  let products =
    List.map (fun ((a, b), v) -> a, b, [ Z.minus_one, v ]) path.areas
    @ List.map (fun ((x, y), (q, r)) -> y, q, [ Z.one, r; Z.minus_one, x ]) path.quotients in
  let rec cover last = function
    | [] -> []
    | (a, b, _) :: rest ->
      let has x = List.exists (fun (a, b, _) -> Term.equal a x || Term.equal b x) in
      let side = if has a rest && not (has b rest) then a else if has b rest && not (has a rest) || last then b else a in
      side :: cover last (List.filter (fun (a, b, _) -> not (Term.equal a side || Term.equal b side)) rest) in
  let given sides =
    let equal x n = [ Z.one, x; Z.neg n, Term.shift 1 Term.zero ] in
    let product (a, b, rest) =
      match List.find_opt (fun (x, _) -> Term.equal x a) sides with
      | Some (_, n) -> (n, b) :: rest
      | None -> (List.assoc b sides, a) :: rest in
    List.map (fun (x, n) -> equal x n) sides @ List.map product products in
  let small = List.map Z.of_int [ 1; 2; 3; -1; 0; 10 ] in
  let values = small @ List.filter (fun n -> not (List.mem n small)) (List.concat_map (fun n -> [ n; Z.neg n ]) literals) in
  let rec choose = function
    | [] -> Seq.return []
    | x :: rest -> Seq.flat_map (fun tail -> Seq.map (fun n -> (x, n) :: tail) (List.to_seq values)) (choose rest) in
  let choices last = Seq.map given (Seq.take 60 (choose (cover last products))) in
  if products = [] then Seq.empty else Seq.append (choices false) (choices true)

(* The arguments of a function, and the position in question, the likely ones first. [missing] is the inequality without a proof. *)
let inputs ~literals ~layouts target (goal : Goal.t) (arguments : Path.value list) (path : Path.t) missing =
  let buffers = List.filter_map (function Path.Buffer b -> Some b | _ -> None) arguments in
  let rec integers : Path.value -> _ = function
    | Int x -> [ x.Term.base ]
    | Made (_, values) -> List.concat_map integers values
    | Unknown { text; _ } ->
      (match List.assoc_opt text path.tags with Some (_, parts, _) -> List.concat_map integers parts | None -> [])
    | _ -> [] in
  let read_values = List.filter_map (fun (read : Path.read) -> read.content) path.reads in
  let rec nested : Path.value -> _ = function
    | Made (_, values) -> List.concat_map (function Path.Buffer b -> [ b ] | v -> nested v) values
    | Unknown { text; _ } ->
      (match List.assoc_opt text path.tags with
       | Some (tag, parts, _) -> nested (Made (tag, parts))
       | None -> [])
    | _ -> [] in
  let buffers = buffers @ List.concat_map nested (arguments @ read_values) in
  let lengths = List.map (fun b -> (Path.length b).base) buffers in
  (* A traversal also allocates its result, so its length counts twice. *)
  let loop, results =
    match goal.loop, traversal goal.func with
    | Some loop, Some { operation = Tabulate | Fill _ | Parallel _; _ } -> true, [ (Path.length loop.array).base ]
    | Some _, Some { operation = Search _; _ } -> true, []
    | _ -> false, [] in
  let position = if loop then [ Target.position ] else [] in
  let variables = lengths @ List.concat_map integers arguments @ position @ List.concat_map integers read_values in
  let lengths = lengths @ results in
  let wrong = match missing with
    | None -> []
    | Some (a, b) -> [ { Order.left = Term.shift 1 b; right = a; proof = "" } ] in
  let solve ~zeros facts =
    let facts = facts @ wrong in
    if goal.sums = None then by_distance target facts variables else by_solver ~zeros goal.anchors facts variables lengths in
  let always arity usual = Native.Function { usual; except = None; arity } in
  let rec blank ty : Native.value =
    match ty with
    | Arrow parts -> always (List.length parts - 1) (blank (List.nth parts (List.length parts - 1)))
    | _ -> match Layouts.constructors layouts ty with
    | _ when Fragment.array ty -> Array { length = Z.zero; default = blank (Fragment.element ty); cells = [] }
    | Some constructors ->
      let tag, types = List.find (fun (_, types) -> not (List.mem ty types)) constructors in
      Native.build layouts ty tag (List.map blank types)
    | _ -> if ty = Program.char then Character '.' else if ty = Program.int then Integer Z.zero else Boolean false in
  (* [cells] finds what is known about the contents of an array. *)
  let rec concrete ~cells values ty (value : Path.value) : Native.value =
    let built tag parts =
      let types = List.assoc tag (Option.get (Layouts.constructors layouts ty)) in
      Native.build layouts ty tag (List.map2 (concrete ~cells values) types parts) in
    match value with
    | Int x when ty = Program.char -> Character (Char.chr (Z.to_int (evaluate values x)))
    | Int x -> Integer (evaluate values x)
    | Bit b -> Boolean b
    (* A test that is an argument answers like it did last on this path. *)
    | Opaque name when Layouts.is_function ty ->
      let answers (call, (bit, _)) = if String.starts_with ~prefix:("(" ^ name ^ " ") call then Some bit else None in
      (match blank ty, List.find_map answers path.bits with
       | Function f, Some bit when f.usual = Boolean false -> Function { f with usual = Boolean bit }
       | other, _ -> other)
    | Opaque name -> Boolean (match Path.bit path name with Some (bit, _) -> bit | None -> false)
    | Made (tag, parts) -> built tag parts
    | Unknown { text; _ } -> (match List.assoc_opt text path.tags with Some (tag, parts, _) -> built tag parts | None -> blank ty)
    | Buffer b ->
      let default = blank b.element in
      let cells = List.filter (fun (_, value) -> value <> default) (cells b) in
      Array { length = evaluate values (Path.length b); default; cells = List.sort compare cells } in
  (* Equal positions can end up with different contents. Then keep those two positions apart
     and try again. This may miss an example, but it ends: no pair can collide twice. *)
  let rec attempt ~zeros facts values =
    let content ~cells (read : Path.read) =
      match read.buffer.element, read.content with
      | Data ("option", [ item ]), content -> Native.Optional (Option.map (concrete ~cells values item) content)
      | item, content -> concrete ~cells values item (Option.get content) in
    let place read = evaluate values read.Path.index, content ~cells:(fun _ -> []) read in
    let rec fill contents = function
      | [] -> Ok contents
      | (read : Path.read) :: rest ->
        let index, value = place read in
        if Z.sign index < 0 || Z.geq index (evaluate values (Path.length read.buffer)) then Error None
        else
          match List.find_opt (fun (name, i, _, _) -> name = read.buffer.name && Z.equal i index) contents with
          | Some (_, _, other, first) when other <> value -> Error (Some (first, read.index))
          | Some _ -> fill contents rest
          | None -> fill ((read.buffer.name, index, value, read.index) :: contents) rest in
    match fill [] path.reads with
    | Error None -> None
    | Error (Some (i, j)) ->
      let apart (i, j) =
        let facts = facts @ [ { Order.left = Term.shift 1 i; right = j; proof = "" } ] in
        Option.map (fun values -> facts, values) (solve ~zeros facts) in
      (match apart (i, j) with
       | Some (facts, values) -> attempt ~zeros facts values
       | None -> Option.bind (apart (j, i)) (fun (facts, values) -> attempt ~zeros facts values))
    | Ok contents ->
      let rec cells (b : Path.buffer) =
        let cell (name, index, _, place) =
          let same (read : Path.read) = read.buffer.name = name && read.index == place in
          if name = b.name then Some (index, content ~cells (List.find same path.reads)) else None in
        List.filter_map cell contents in
      Some (List.map2 (concrete ~cells values) goal.func.inputs arguments, if loop then Names.find_opt Target.position values else None) in
  let facts = Order.facts path.order in
  let example zeros = Option.bind (solve ~zeros facts) (attempt ~zeros facts) in
  Seq.filter_map example (Seq.cons [] (fixed ~literals path))
