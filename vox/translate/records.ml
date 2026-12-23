(* Records: how the reader's fields fit the declarations. Then the types next to machine
   arithmetic: enumerations, and records of integers, Booleans and enumerations. *)
open Program

(* The reader resolved each field. Check it again against the declaration. *)
let check ~file declarations =
  let records = List.filter (fun d -> d.record <> None) (data_types declarations) in
  let distinct items = List.length (List.sort_uniq compare items) = List.length items in
  let well_formed d =
    let labels = Option.get d.record in
    let one = match d.variants with [ v ] -> List.compare_lengths v.fields labels = 0 | _ -> false in
    if labels = [] || not one || not (distinct (List.map (fun l -> l.label) labels))
       || not (distinct (List.map (fun l -> l.label_uid) labels)) then
      Issue.unsupported ~file d.data_span "record fields must be distinct" in
  List.iter well_formed records;
  let fail span message = Issue.unsupported ~file span "%s" message in
  let family span (record : constructor) width =
    match List.find_opt (fun d -> d.data_name = record.family) records with
    | Some ({ variants = [ v ]; record = Some labels; _ }) when v.variant = record.tag ->
      if List.length labels <> width then fail span "unexpected layout for record";
      labels
    | _ -> fail span "unexpected record constructor" in
  let typed span (record : constructor) = function
    | Data (name, _) when name = record.family -> ()
    | _ -> fail span "unexpected record type" in
  let pattern p =
    match p.shape with
    | Case { constructor; parts; width = Some width } ->
      ignore (family p.pattern_span constructor width);
      if List.length parts <> width then fail p.pattern_span "unexpected field count in record";
      typed p.pattern_span constructor p.pattern_type
    | _ -> () in
  let expression (e : expr) =
    match e.term with
    | Field { base; index; label; uid; record; width } ->
      (match List.nth_opt (family e.span record width) index with
       | Some known when known.label = label && known.label_uid = uid -> ()
       | _ -> fail e.span "projection disagrees with the declared field");
      typed e.span record base.ty
    | Record { base; fields; record; width } ->
      ignore (family e.span record width);
      if List.length fields <> width || (base = None && List.mem None fields) then
        fail e.span "unexpected field count in record";
      typed e.span record e.ty
    | _ -> () in
  let func f =
    let all = expressions f in
    let patterns = f.params @ List.map (fun c -> c.pattern) (all_cases f) @ List.concat_map bound all in
    List.iter pattern (List.concat_map inside patterns);
    List.iter expression all in
  if records <> [] then List.iter func (functions declarations)

(* A type with constructors only. *)
let enumeration d =
  d.record = None && d.data_arity = 0 && d.variants <> [] && List.for_all (fun v -> v.fields = []) d.variants

let find layouts = function
  | Data (name, []) -> List.find_opt (fun d -> d.data_name = name) layouts
  | _ -> None

let record layouts ty = Option.bind (find layouts ty) (fun d -> if d.record = None then None else Some d)

(* The constructors of an enumeration. *)
let tags layouts ty =
  Option.bind (find layouts ty) (fun d -> if d.record = None then Some (List.map (fun v -> v.variant) d.variants) else None)

let layouts declarations =
  let types = data_types declarations in
  let enumerations = List.filter enumeration types in
  let plain t = t = int || t = bool || find enumerations t <> None in
  let flat d = d.record <> None && d.data_arity = 0 && List.for_all (fun v -> List.for_all plain v.fields) d.variants in
  List.filter (fun d -> enumeration d || flat d) types

let fields d = match d.variants with [ v ] -> v.fields | _ -> invalid_arg "Records.fields"
let labels d = List.map (fun l -> l.label) (Option.get d.record)
let tag d = (List.hd d.variants).variant
let projection d i = Text.indexed "field" i ^ d.data_name

(* The condition that every integer in a record fits. *)
let validity d = if List.mem int (fields d) then Some ("fits₀" ^ d.data_name) else None

let scalar layouts t = Fragment.scalar t || tags layouts t <> None
let value layouts = function Data ("option", [ t ]) -> t <> char && scalar layouts t | t -> scalar layouts t
let supported layouts t = record layouts t <> None || value layouts t

(* The layouts that a function uses, in the order in which it mentions them. *)
let used layouts f =
  let rec types e =
    let clause c = List.map (fun p -> p.pattern_type) (inside c.pattern) @ List.concat_map types (case_parts c) in
    let pattern p = List.map (fun p -> p.pattern_type) (inside p) in
    e.ty ::
    (match e.term with
     | Let (p, a, b) -> pattern p @ types a @ types b
     | Match (a, cases) -> types a @ List.concat_map clause cases
     | _ -> List.concat_map types (children e)) in
  let body = match f.body with
    | Expression e -> types e
    | Function_cases cases -> List.concat_map (fun c -> List.concat_map types (case_parts c)) cases in
  let rec add found t =
    match t, find layouts t with
    | Data ("option", [ t ]), _ -> add found t
    | _, Some d when not (List.memq d found) ->
      let inside = if d.record = None then [] else fields d in
      List.fold_left add found inside @ [ d ]
    | _ -> found in
  List.fold_left add [] (List.map Fragment.element (f.inputs @ [ f.output ]) @ body)

let test tag = "is₀" ^ tag
let cases family = "cases₀" ^ family

(* A test for each constructor, and a proof by cases that says which one it is. *)
let choices d =
  let tags = List.map (fun v -> v.variant) d.variants in
  let test tag =
    let row other = Printf.sprintf "%s %s = %b" (test tag) other (tag = other) in
    String.concat "\n" (Printf.sprintf "abbrev pub %s : %s → Bool" (test tag) d.data_name :: List.map row tags) in
  let premise tag = Printf.sprintf "(x₀ ≡ %s → A)" tag in
  let row i tag =
    let used j _ = if i = j then "p₀" else "_" in
    Printf.sprintf "%s %s %s = p₀ refl" (cases d.data_name) tag (String.concat " " (List.mapi used tags)) in
  let split =
    Printf.sprintf "pub %s : {A : Type 0} → (x₀ : %s) → %s → A" (cases d.data_name) d.data_name
      (String.concat " → " (List.map premise tags)) in
  List.map test tags @ [ String.concat "\n" (split :: List.mapi row tags) ]

(* A function for each field, and the condition for each record that is returned or stored. *)
let definitions layouts functions =
  let add found d = if List.memq d found then found else found @ [ d ] in
  let used = List.fold_left add [] (List.concat_map (used layouts) functions) in
  let bounded =
    List.concat_map (fun f ->
      Fragment.element f.output :: List.map Fragment.element (List.filter Fragment.array f.inputs)) functions in
  let fields_of d =
    let count = List.length (fields d) in
    let getter i ty =
      let name = projection d i in
      let parameters = List.init count (fun j -> if i = j then "v₀" else "_") in
      Printf.sprintf "abbrev pub %s : %s → %s\n%s (%s) = v₀" name d.data_name (Spelling.ty ty) name
        (String.concat " " (tag d :: parameters)) in
    let condition name =
      let part i ty = if ty = int then Some (Printf.sprintf "Machine.Fits low₀ high₀ (%s row₀)" (projection d i)) else None in
      Printf.sprintf "abbrev pub %s : ℤ → ℤ → %s → Type 0\n%s low₀ high₀ row₀ = %s" name d.data_name name
        (String.concat " × " (List.filter_map Fun.id (List.mapi part (fields d)))) in
    let needed = if List.mem (Data (d.data_name, [])) bounded then validity d else None in
    List.mapi getter (fields d) @ List.map condition (Option.to_list needed) in
  List.concat_map (fun d -> if d.record = None then choices d else fields_of d) used
