(* The arguments that a recursive function on plain data takes apart. In every call to itself, the
   first of them gets smaller, or it stays the same and the next one gets smaller:

     let rec merge a b = match a, b with
       | [], l | l, [] -> l
       | x :: a', y :: b' -> if x <= y then x :: merge a' b else y :: merge a b'

   AnTT accepts such a function if the patterns of its clauses show all of these arguments. *)
open Program

let slot p = match p.shape with Bind { slot; _ } -> Some slot | _ -> None
let place f x = List.find_index (fun p -> slot p = Some x) f.params

(* The variables for a whole value, and those for something inside it. *)
let rec wholes p = match p.shape with
  | Bind { slot; _ } -> [ slot ]
  | Alias (p, q) -> wholes p @ wholes q
  | _ -> []

let within_ p = List.filter (fun x -> not (List.mem x (wholes p))) (List.filter_map slot (inside p))

(* The rows of a match on several arguments at once, one pattern for each. *)
let rec rows width p =
  match p.shape with
  | Product parts -> Some [ parts ]
  | Any -> Some [ List.init width (fun _ -> { p with pattern_type = Tuple [] }) ]
  | Or (a, b) -> Option.bind (rows width a) (fun a -> Option.map (fun b -> a @ b) (rows width b))
  | _ -> None

type t = { places : int list; clauses : (pattern list * expr) list }

(* Does every call in this clause get closer to an end, looking at the arguments [places] in this order? *)
let closer f places (patterns, body) =
  let call (e : expr) = match e.term with
    | Call (name, args) when name = f.name ->
      let rec smaller = function
        | [] -> false
        | i :: rest ->
          match (List.nth args i).term with
          | Var x -> List.mem x (within_ (List.nth patterns i)) || ((List.mem x (wholes (List.nth patterns i)) || slot (List.nth f.params i) = Some x) && smaller rest)
          | _ -> false in
      smaller places
    | Function name -> name <> f.name
    | _ -> true in
  List.for_all call (within body)

(* A function that starts with a match on several of its arguments, with one pattern for each of all
   its arguments in every clause. *)
let together f =
  match f.body with
  | Expression { term = Match ({ term = Pair parts; _ }, cases); _ } when f.recursive && not (has_guard cases) ->
    let own (e : expr) = match e.term with Var x -> place f x | _ -> None in
    let found = List.filter_map own parts in
    if List.compare_lengths (List.sort_uniq compare found) parts <> 0 then None
    else begin
      let clauses (c : case) =
        let full row = List.mapi (fun i p -> match List.assoc_opt i (List.combine found row) with
          | Some { shape = Any | Omitted; _ } | None -> p
          | Some q -> q) f.params in
        Option.map (List.map (fun row -> full row, c.body)) (rows (List.length parts) c.pattern) in
      let clauses = List.map clauses cases in
      if List.mem None clauses then None
      else
        let clauses = List.concat_map Option.get clauses in
        let pairs = List.concat_map (fun i -> List.filter_map (fun j -> if i = j then None else Some [ i; j ]) found) found in
        List.find_opt (fun places -> List.for_all (closer f places) clauses) (List.map (fun i -> [ i ]) found @ pairs)
        |> Option.map (fun places -> { places; clauses })
    end
  | _ -> None

(* The arguments that a recursive function takes apart, the first one first. *)
let places f =
  let find test = Option.to_list (List.find_index (fun p -> test p.shape) f.params) in
  match f.body with
  | Function_cases _ -> [ List.length f.params ]
  | Expression { term = Match ({ term = Var subject; _ }, _); _ } -> Option.to_list (place f subject)
  | Expression _ ->
    match together f with
    | Some { places; _ } -> places
    | None -> find (function Case _ -> true | _ -> false)
