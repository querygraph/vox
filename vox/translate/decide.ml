(* Turn a match into choices that each look at one constructor. The cases are tried in order. As
   long as they ask about the same value, one choice settles all of them. *)
open Program

(* A value that a pattern asks about: a variable, or a part of one. *)
type place = Resolved.expr

type test = { place : place; tag : string; parts : pattern list }

(* One way in which a case can apply. All of its tests have to hold. *)
type row = { case : int; tests : test list; names : (int * place) list }

type tree =
  | Reached of { case : int; names : (int * place) list; next : tree option }  (* [next] is for a guard that fails. *)
  | Choice of { place : place; arms : (string * int option list * tree) list }

type t = {
  file : string;
  layouts : Layouts.t;
  guarded : int -> bool;
  fresh : unit -> int;
}

let rec key (p : place) =
  match p.node with
  | Var slot -> [ slot ]
  | Field { index; base } -> index :: key base
  | _ -> invalid_arg "Decide.key"

let root p = List.hd (List.rev (key p))
let part (base : place) index ty : place = { node = Field { index; base }; source = { base.source with ty } }

let nothing = [ [], [] ]
let both xs ys = List.concat_map (fun (tests, names) -> List.map (fun (more, others) -> tests @ more, names @ others) ys) xs

(* What a pattern asks, and the names that it gives. An or-pattern has several answers. *)
let rec read t (x : place) p =
  let fail message = Issue.unsupported ~file:t.file p.pattern_span "%s" message in
  let ty = Resolved.ty x in
  if p.shape <> Omitted && p.pattern_type <> ty then fail "this pattern has a different type from its subject";
  let inside parts =
    match Layouts.fields t.layouts ty with
    | Some types when List.compare_lengths types parts = 0 -> all t (List.mapi (fun i (ty, p) -> part x i ty, p) (List.combine types parts))
    | _ -> fail "expected a record or a tuple of values that Vox can check" in
  match p.shape with
  | Any | Omitted -> nothing
  | Bind { slot; _ } -> [ [], [ slot, x ] ]
  | Alias (a, b) -> both (read t x a) (read t x b)
  | Or (a, b) -> read t x a @ read t x b
  | Product parts | Case { parts; width = Some _; _ } -> inside parts
  | Case { constructor = { tag; _ }; parts; width = None } ->
    if ty <> bool && Layouts.choices t.layouts ty = None then fail "expected a constructor of a type that Vox can check";
    [ [ { place = x; tag; parts } ], [] ]

and all t places = List.fold_left (fun rows (x, p) -> both rows (read t x p)) nothing places

let row case (tests, names) = { case; tests; names }

(* Two alternatives that bind different parts, with a guard: OCaml only tries the first that fits. *)
let distinct t p answers =
  let named (_, names) = List.sort compare (List.map (fun (slot, x) -> slot, key x) names) in
  match answers with
  | first :: rest when List.exists (fun other -> named other <> named first) rest ->
    Issue.unsupported ~file:t.file p.pattern_span "write the alternatives of this pattern as separate cases, because it has a guard"
  | _ -> ()

let rec tree t ~span ~taken rows =
  match rows with
  | [] -> Issue.unsupported ~file:t.file span "expected an exhaustive match"
  | { case; tests = []; names } :: rest ->
    Reached { case; names; next = if t.guarded case then Some (tree t ~span ~taken rest) else None }
  | { tests = { place; _ } :: _; _ } :: _ ->
    let ty = Resolved.ty place and here = key place in
    let asked row = List.partition (fun test -> key test.place = here) row.tests in
    let arm (tag, types) =
      let fits row = List.for_all (fun test -> test.tag = tag) (fst (asked row)) in
      let rows = List.filter fits rows in
      let parts = List.concat_map (fun row -> List.map (fun test -> test.parts) (fst (asked row))) rows in
      (* A part keeps the name that the first pattern gives it. *)
      let slot i =
        let patterns = List.map (fun parts -> List.nth parts i) parts in
        let named p = match p.shape with Bind { slot; _ } when not (List.mem slot taken) -> Some slot | _ -> None in
        match List.find_map named patterns with
        | None when List.for_all (fun p -> p.shape = Any || p.shape = Omitted) patterns -> None
        | None -> Some (t.fresh ())
        | found -> found in
      let slots = List.mapi (fun i _ -> slot i) types in
      let inner = List.map2 (fun slot ty -> Option.map (fun slot : place -> { node = Var slot; source = { place.source with ty } }) slot) slots types in
      let specialize row =
        let mine, others = asked row in
        let read test = all t (List.concat (List.map2 (fun x p -> match x with Some x -> [ x, p ] | None -> []) inner test.parts)) in
        let more = List.fold_left (fun found test -> both found (read test)) nothing mine in
        List.map (fun (tests, names) -> { row with tests = tests @ others; names = row.names @ names }) more in
      tag, slots, tree t ~span ~taken:(List.filter_map Fun.id slots @ taken) (List.concat_map specialize rows) in
    let constructors = if ty = bool then [ "true", []; "false", [] ] else Option.get (Layouts.choices t.layouts ty) in
    Choice { place; arms = List.map arm constructors }

(* Every place where a case is reached, with the names that it has there. *)
let rec reached = function
  | Reached { case; names; next } -> (case, names) :: Option.fold ~none:[] ~some:reached next
  | Choice { arms; _ } -> List.concat_map (fun (_, _, tree) -> reached tree) arms

(* Write a case only once if it is reached more than once, as long as it needs no part that only
   one of the ways there has found. [outer] has the variables from outside the match. *)
let shared ~outer tree case =
  let mine = List.filter_map (fun (other, names) -> if other = case then Some names else None) (reached tree) in
  let same names = List.map (fun (slot, x) -> slot, key x) names in
  match mine with
  | first :: (_ :: _ as rest) ->
    List.for_all (fun (_, x) -> List.mem (root x) outer) first && List.for_all (fun names -> same names = same first) rest
  | _ -> false
