(* Why a function that counts its steps comes to an end: something gets smaller in every call that
   it makes to itself. *)
open Program

(* The numbers are places of arguments. *)
type t =
  | Above_low of int  (* An integer, down to the smallest one. *)
  | Below_high of int  (* An integer, up to the largest one. *)
  | Gap of int * int  (* The first integer minus the second one. *)
  | Sum of int * int
  | Rest of int * int  (* What is left of a sum that grows. *)
  | Depth of int list  (* How deep a list or a tree is, or two of them together. *)

let places = function
  | Above_low i | Below_high i -> [ i ]
  | Gap (i, j) | Sum (i, j) | Rest (i, j) -> [ i; j ]
  | Depth places -> places

(* The same for arguments that are in other places. *)
let move place = function
  | Above_low i -> Above_low (place i)
  | Below_high i -> Below_high (place i)
  | Gap (i, j) -> Gap (place i, place j)
  | Sum (i, j) -> Sum (place i, place j)
  | Rest (i, j) -> Rest (place i, place j)
  | Depth places -> Depth (List.map place places)

(* The number that gets smaller, for a theorem about these inputs. *)
let measure layouts inputs by =
  let name i = Text.indexed "p" i in
  let argument i = Term.atom (name i) in
  match by with
  | Above_low i -> Goal.difference (argument i) Path.low
  | Below_high i -> Goal.difference Path.high (argument i)
  | Gap (i, j) -> Goal.difference (argument i) (argument j)
  | Sum (i, j) -> Goal.sum (argument i) (argument j)
  | Rest (i, j) -> Goal.left_of (argument i) (argument j)
  | Depth places -> Goal.deeper (List.map (fun i -> Option.get (Model.depth layouts (List.nth inputs i) (name i))) places)

(* What may get smaller in every call. An argument that some call passes on unchanged can't. *)
let candidates layouts (d : Resolved.definition) =
  let f = d.func in
  let rec calls (e : Resolved.expr) =
    (match e.node with Again { args; _ } -> [ args ] | _ -> []) @ List.concat_map calls (Resolved.children e) in
  let calls = List.concat_map calls (Resolved.parts d.body) in
  let slots = List.map Resolved.slot f.params in
  let kept i args = match (List.nth args i : Resolved.expr).node with Var slot -> Some slot = List.nth slots i | _ -> false in
  let changes places = List.for_all (fun args -> not (List.for_all (fun i -> kept i args) places)) calls in
  let these test = List.concat (List.mapi (fun i ty -> if test ty then [ i ] else []) f.inputs) in
  let integers = these (fun ty -> ty = int) and deep = these (fun ty -> Model.depth layouts ty "" <> None) in
  let alone i = if changes [ i ] then [ Above_low i; Below_high i ] else [] in
  let both i j =
    if i = j || not (changes [ i; j ]) then [] else Gap (i, j) :: (if i < j then [ Sum (i, j); Rest (i, j) ] else []) in
  let together i = List.filter_map (fun j -> if i < j && changes [ i; j ] then Some (Depth [ i; j ]) else None) deep in
  List.filter_map (fun i -> if changes [ i ] then Some (Depth [ i ]) else None) deep
  @ List.concat_map together deep
  @ List.concat_map alone integers
  @ List.concat_map (fun i -> List.concat_map (both i) integers) integers

let number steps = Term.atom (Text.app "pos₀" [ steps ])

let natural depth : Order.fact = { left = Term.zero; right = number depth; proof = Text.app "Recursion.natural" [ depth ] }

(* A function starts with a number of steps that is enough for any of these reasons. The facts
   about that number, for these inputs. *)
let plenty layouts goal order inputs =
  let known =
    match Goal.prove goal order Path.low Path.high with Some proof -> proof | None -> failwith "the limits are in order" in
  let widest =
    Goal.enough (Goal.difference Path.high Path.low) (number (Model.total layouts [])) (Text.app "Recursion.enough" [ known ]) in
  let add (before, facts) (ty, x) =
    match Model.depth layouts ty x with
    | None -> before, facts
    | Some depth ->
      let after = before @ [ ty, x ] in
      let rest = Model.total layouts before in
      let sum : Order.fact =
        { left = Term.combine Plus (number depth) (number rest); right = number (Model.total layouts after);
          proof = Text.app "Recursion.add" [ depth; rest ] } in
      after, sum :: natural depth :: facts in
  widest :: snd (List.fold_left add ([], []) inputs)
