type bound = { constant : Z.t; terms : (int * Z.t) list }

type answer =
  | Contradiction of (int * Z.t) list
  | Point of Z.t array
  | Unknown

(* Bound i has a slack, numbered i, that must not be negative. The unknowns come after
   the slacks and are free. Each row gives one basic variable in terms of the others,
   which are all zero. So the constants are the current values. *)
module Columns = Map.Make (Int)
module Rows = Map.Make (Int)

type row = { value : Q.t; columns : Q.t Columns.t }

let find columns x = Option.value (Columns.find_opt x columns) ~default:Q.zero

let nonzero q = if Q.sign q = 0 then None else Some q

(* row + k * other *)
let add row k other =
  let sum _ a b =
    match a, b with
    | a, None -> a
    | None, Some b -> Some (Q.mul k b)
    | Some a, Some b -> nonzero (Q.add a (Q.mul k b))
  in
  { value = Q.add row.value (Q.mul k other.value);
    columns = Columns.merge sum row.columns other.columns }

(* Make [enter] basic in place of [leave]. *)
let pivot rows ~leave ~enter =
  let row = Rows.find leave rows in
  let scale = Q.neg (Q.inv (Columns.find enter row.columns)) in
  let solved =
    { value = Q.mul scale row.value;
      columns =
        Columns.remove enter row.columns
        |> Columns.add leave Q.minus_one
        |> Columns.map (Q.mul scale) }
  in
  let substitute other =
    match Columns.find_opt enter other.columns with
    | None -> other
    | Some k -> add { other with columns = Columns.remove enter other.columns } k solved
  in
  Rows.remove leave rows |> Rows.map substitute |> Rows.add enter solved

let first test columns =
  Columns.to_seq columns |> Seq.find (fun (x, k) -> test x k) |> Option.map fst

(* Clear the denominators of a row that can't reach zero. *)
let explain slack row =
  let scale =
    Columns.fold (fun _ k n -> Z.lcm (Q.den k) n) row.columns (Q.den row.value) in
  let weight k = Q.num (Q.mul (Q.neg k) (Q.of_bigint scale)) in
  Columns.map weight row.columns |> Columns.add slack scale |> Columns.bindings

(* Bland's rule. Always take the first choice, so that the search ends. *)
let rec feasible slacks rows =
  let negative (x, row) = x < slacks && Q.sign row.value < 0 in
  match Seq.find negative (Rows.to_seq rows) with
  | None -> Ok rows
  | Some (leave, row) ->
    match first (fun x k -> x >= slacks || Q.sign k > 0) row.columns with
    | None -> Error (explain leave row)
    | Some enter -> feasible slacks (pivot rows ~leave ~enter)

(* Lower the sum of [sizes], which is kept as one more row without a bound. A free unknown
   may enter in either direction and never leaves. *)
let shorten slacks rows sizes ~objective =
  let cost =
    List.fold_left
      (fun cost x ->
         let row =
           Option.value (Rows.find_opt x rows)
             ~default:{ value = Q.zero; columns = Columns.singleton x Q.one } in
         add cost Q.one row)
      { value = Q.zero; columns = Columns.empty } sizes
  in
  let rec improve rows =
    let cost = (Rows.find objective rows).columns in
    match first (fun x k -> x >= slacks || Q.sign k < 0) cost with
    | None -> rows
    | Some enter ->
      let up = Q.sign (Columns.find enter cost) < 0 in
      let nearest x row best =
        let k = find row.columns enter in
        let fall = if up then Q.neg k else k in
        if x >= slacks || Q.sign fall <= 0 then best
        else
          let distance = Q.div row.value fall in
          match best with
          | Some (d, _) when Q.leq d distance -> best
          | _ -> Some (distance, x)
      in
      match Rows.fold nearest rows None with
      | None -> rows  (* There is no least sum. Keep a feasible point. *)
      | Some (_, leave) -> improve (pivot rows ~leave ~enter)
  in
  improve (Rows.add objective cost rows)

let floor q = Z.fdiv (Q.num q) (Q.den q)
let ceiling q = Z.cdiv (Q.num q) (Q.den q)

(* To the nearest integer, and to the even one of two. *)
let round q =
  let below = floor q in
  let side = Q.compare (Q.sub q (Q.of_bigint below)) (Q.of_ints 1 2) in
  if side > 0 || (side = 0 && Z.is_odd below) then Z.succ below else below

let holds point { constant; terms } =
  let sum = List.fold_left (fun sum (x, k) -> Z.add sum (Z.mul k point.(x))) constant terms in
  Z.sign sum >= 0

let values ~slacks ~unknowns rows =
  Array.init unknowns (fun x -> match Rows.find_opt (slacks + x) rows with None -> Q.zero | Some row -> row.value)

(* A rational solution says nothing about the integers. Try those nearby on every bound. *)
let integer_point bounds ~unknowns rows =
  let values = values ~slacks:(Array.length bounds) ~unknowns rows in
  let nearby whole =
    let point = Array.map whole values in
    if Array.for_all (holds point) bounds then Some point else None
  in
  List.find_map nearby [ round; floor; ceiling ]

let total sizes point = List.fold_left (fun sum x -> Z.add sum point.(x)) Z.zero sizes

let start bounds =
  let slacks = Array.length bounds in
  let row { constant; terms } =
    let column (x, k) = Option.map (fun k -> slacks + x, k) (nonzero (Q.of_bigint k)) in
    { value = Q.of_bigint constant; columns = Columns.of_list (List.filter_map column terms) }
  in
  feasible slacks (Rows.of_seq (Array.to_seqi (Array.map row bounds)))

let solve ~unknowns bounds = Result.map (values ~slacks:(Array.length bounds) ~unknowns) (start bounds)

let search ~unknowns ?sizes bounds =
  let slacks = Array.length bounds in
  match start bounds, sizes with
  | Error weights, _ -> Contradiction weights
  | Ok _, None -> Unknown
  | Ok rows, Some sizes ->
    let near rows = integer_point bounds ~unknowns rows in
    let shorter () =
      shorten slacks rows (List.map (( + ) slacks) sizes) ~objective:(slacks + unknowns) |> near in
    match near rows, if sizes = [] then None else shorter () with
    | None, None -> Unknown
    | Some point, None | None, Some point -> Point point
    | Some point, Some shorter ->
      Point (if Z.lt (total sizes shorter) (total sizes point) then shorter else point)
