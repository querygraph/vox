(* Make a counterexample easier to read: fewer elements and simpler integers, as long as the same
   thing goes wrong. *)
open Program

(* An integer can only be replaced by one that comes before it here. All others come last. The
   program's own constants say more to its reader than the limits do. *)
let simple (target : Target.t) ~literals =
  let first = Z.[ zero; one; minus_one; of_int 2 ] and limits = [ target.maximum; target.minimum ] in
  let own = List.filter (fun n -> not (List.exists (Z.equal n) (first @ limits))) literals in
  first @ List.sort_uniq (fun a b -> compare (Z.abs a, Z.sign b) (Z.abs b, Z.sign a)) own @ limits

let rec before n = function m :: rest when not (Z.equal m n) -> m :: before n rest | _ -> []

(* Values with one thing less in them, the largest steps first. *)
let rec values simple layouts ty (value : Native.value) : Native.value list =
  let one types parts build =
    let change i (ty, part) =
      let replace part = build (List.mapi (fun j other -> if i = j then part else other) parts) in
      List.map replace (values simple layouts ty part) in
    List.concat (List.mapi change (List.combine types parts)) in
  match value with
  | Integer n -> List.map (fun m -> Native.Integer m) (before n simple)
  | Boolean true -> [ Boolean false ]
  | Array a when ty = string && Z.sign a.length > 0 -> [ Native.text "" ]
  | Optional (Some v) ->
    let item = match ty with Data (_, [ item ]) -> item | _ -> ty in
    Native.Optional None :: List.map (fun v -> Native.Optional (Some v)) (values simple layouts item v)
  | Constructor (tag, parts) ->
    let types = List.assoc tag (Option.get (Layouts.constructors layouts ty)) in
    let inner = List.filter_map (fun (ty', part) -> if ty' = ty then Some part else None) (List.combine types parts) in
    inner @ one types parts (fun parts : Native.value -> Constructor (tag, parts))
  | Together parts ->
    one (Option.get (Layouts.fields layouts ty)) parts (fun parts : Native.value -> Together parts)
  | Record fields ->
    let names, parts = List.split fields in
    one (Option.get (Layouts.fields layouts ty)) parts (fun parts : Native.value -> Record (List.combine names parts))
  | Function { except = Some _; usual; arity } -> [ Function { except = None; usual; arity } ]
  | Boolean false | Character _ | Array _ | Function _ | Optional None -> []

let rec integers : Native.value -> Z.t list = function
  | Integer n -> [ n ]
  | Constructor (_, parts) | Together parts -> List.concat_map integers parts
  | Record fields -> List.concat_map (fun (_, part) -> integers part) fields
  | Optional (Some v) -> integers v
  | Boolean _ | Character _ | Array _ | Function _ | Optional None -> []

let rec replace n m : Native.value -> Native.value = function
  | Integer k when Z.equal k n -> Integer m
  | Constructor (tag, parts) -> Constructor (tag, List.map (replace n m) parts)
  | Together parts -> Together (List.map (replace n m) parts)
  | Record fields -> Record (List.map (fun (name, part) -> name, replace n m part) fields)
  | Optional (Some v) -> Optional (Some (replace n m v))
  | value -> value

(* The same integer in several places often has to change in all of them. *)
let together simple inputs =
  let change n = List.map (fun m -> List.map (replace n m) inputs) (before n simple) in
  List.concat_map change (List.sort_uniq Z.compare (List.concat_map integers inputs))

(* How many inputs to try. Each step leaves less to change, so this only bounds the time. *)
let limit = 2000

(* [fails] says what goes wrong for some inputs, if it is the same thing. *)
let example target ~literals layouts types ~fails inputs found =
  let simple = simple target ~literals in
  let tries = ref limit in
  let attempt inputs = decr tries; if !tries < 0 then None else Option.map (fun found -> inputs, found) (fails inputs) in
  let smaller inputs =
    let change i (ty, input) = List.map (fun v -> List.mapi (fun j other -> if i = j then v else other) inputs) (values simple layouts ty input) in
    List.concat (List.mapi change (List.combine types inputs)) @ together simple inputs in
  let rec go inputs found =
    match List.find_map attempt (smaller inputs) with
    | Some (inputs, found) -> go inputs found
    | None -> inputs, found in
  if List.exists (Fragment.exists_type (Layouts.recursive layouts)) types then go inputs found else inputs, found
