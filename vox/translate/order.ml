type fact = { left : Term.t; right : Term.t; proof : string }
type search = fact list -> (Term.t * Term.t) option -> string option

(* A chain of facts from one base to another, with the sum of their weights. *)
type route = { cost : int; path : fact list }

type routes =
  | Routes of (string, int) Hashtbl.t * route option array array
  | Cycle of string * fact list  (* The facts lead from a base back to less than itself. *)

(* Each order is built and used while translating one module, on one domain. *)
type t = { facts : fact list; search : search option; routes : routes Lazy.t }

let weight f = Term.offset f.right - Term.offset f.left

let compose = function
  | [] -> None
  | first :: rest ->
    Some (List.fold_left (fun p q -> Text.app "Machine.before" [ p; q ]) first rest)

let move steps proof =
  let step proof c = Text.app (if c = '+' then "Machine.raise" else "Machine.lower") [ proof ] in
  String.fold_left step proof steps

(* The last place where a step is undone by the next one. *)
let last_reversal steps =
  let rec back i = if i < 0 then None else if steps.[i] <> steps.[i + 1] then Some i else back (i - 1) in
  back (String.length steps - 2)

(* Remove reversals one at a time. The steps outside each one apply to both sides. *)
let cancellations ~undo (term : Term.t) =
  let rec go (term : Term.t) =
    match last_reversal term.steps with
    | None -> []
    | Some i ->
      let head = Term.keep i term in
      let outer = String.sub term.steps (i + 2) (String.length term.steps - i - 2) in
      let rule = (if undo then "Machine.un" else "Machine.") ^ if term.steps.[i] = '-' then "pred" else "succ" in
      move outer (Text.app rule [ Term.show head ]) :: go (Term.extend outer head)
  in
  go term

(* From one shift of a base to a later one. *)
let bridge (a : Term.t) (b : Term.t) =
  let step rule t = Text.app rule [ Term.show t ] in
  if Term.equal a b then []
  else if Term.equal (Term.shift 1 a) b then [ step "Machine.step" a ]
  else if Term.equal (Term.shift (-1) b) a then [ step "Machine.back" b ]
  else begin
    let first = Term.offset a and last = Term.offset b in
    if a.base <> b.base || first > last then invalid_arg "Order.bridge";
    let plain = Term.keep 0 a in
    let climb i =
      let i = first + i in
      if i < 0 then step "Machine.back" (Term.shift (i + 1) plain)
      else step "Machine.step" (Term.shift i plain) in
    cancellations ~undo:true a
    @ List.init (last - first) climb
    @ List.rev (cancellations ~undo:false b)
  end

(* Move each fact x+a <= y+b along to x+t <= y+t+(b-a). *)
let replay a b path =
  let rec chain current = function
    | [] -> bridge current b
    | fact :: rest ->
      let delta = Term.offset current - Term.offset fact.left in
      bridge current (Term.shift delta fact.left)
      @ (move (Term.steps delta) fact.proof :: chain (Term.shift delta fact.right) rest)
  in
  Option.value (compose (chain a path)) ~default:(Text.app "Machine.same" [ Term.show a ])

exception Found of int * fact list

(* The shortest route between any two bases, or a cycle that loses. *)
let connect facts =
  let index = Hashtbl.create 16 in
  let number base =
    match Hashtbl.find_opt index base with
    | Some i -> i
    | None -> let i = Hashtbl.length index in Hashtbl.add index base i; i
  in
  let edges = List.map (fun f -> let a = number f.left.base in a, number f.right.base, f) facts in
  let n = Hashtbl.length index in
  let routes = Array.init n (fun i ->
    Array.init n (fun j -> if i = j then Some { cost = 0; path = [] } else None)) in
  let shorter cost = function None -> true | Some known -> cost < known.cost in
  let add (a, b, fact) =
    let cost = weight fact in
    if shorter cost routes.(a).(b) then routes.(a).(b) <- Some { cost; path = [ fact ] } in
  List.iter add edges;
  let through mid a b =
    match routes.(a).(mid), routes.(mid).(b) with
    | Some start, Some rest when shorter (start.cost + rest.cost) routes.(a).(b) ->
      let path = start.path @ rest.path in
      if a = b then raise (Found (a, path));
      routes.(a).(b) <- Some { cost = start.cost + rest.cost; path }
    | _ -> ()
  in
  try
    for mid = 0 to n - 1 do
      for a = 0 to n - 1 do
        if routes.(a).(mid) <> None then for b = 0 to n - 1 do through mid a b done
      done
    done;
    Routes (index, routes)
  with Found (a, path) ->
    let named = Hashtbl.fold (fun base i found -> if i = a then base else found) index "" in
    Cycle (named, path)

let make ?search facts = { facts; search; routes = lazy (connect facts) }
let extend t more = make ?search:t.search (t.facts @ more)
let facts t = t.facts

let route t a b =
  match Lazy.force t.routes with
  | Cycle _ -> None
  | Routes (index, routes) ->
    match Hashtbl.find_opt index a, Hashtbl.find_opt index b with
    | Some a, Some b -> routes.(a).(b)
    | _ -> None

let distance t a b = if a = b then Some 0 else Option.map (fun r -> r.cost) (route t a b)

let search t goal = Option.bind t.search (fun search -> search t.facts goal)

let contradiction t =
  match Lazy.force t.routes with
  | Cycle (base, path) ->
    let x = Term.atom base in
    let proof = replay (Term.shift 1 x) x path in
    Some (Printf.sprintf "(Machine.impossible {x = %s} %s)" base proof)
  | Routes _ -> search t None

let prove t (a : Term.t) (b : Term.t) =
  let gap = Term.offset b - Term.offset a in
  let stated f = Term.equal f.left a && Term.equal f.right b in
  if a.base = b.base && gap >= 0 then Some (replay a b [])
  else
    match List.find_opt stated t.facts with
    | Some fact -> Some fact.proof
    | None ->
      match route t a.base b.base, Lazy.force t.routes with
      | Some { cost; path }, _ when cost <= gap -> Some (replay a b path)
      | _, Cycle _ -> contradiction t
      | _ -> search t (Some (a, b))
