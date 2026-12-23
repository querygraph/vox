(* Records: how the reader's fields fit the declarations, and records of integers and
   Booleans next to machine arithmetic. *)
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

(* The record types whose fields are all integers or Booleans. *)
let layouts declarations =
  let plain d =
    d.record <> None && d.data_arity = 0
    && match d.variants with [ v ] -> List.for_all (fun t -> t = int || t = bool) v.fields | _ -> false in
  List.filter plain (data_types declarations)

let find layouts = function
  | Data (name, []) -> List.find_opt (fun d -> d.data_name = name) layouts
  | _ -> None

let fields d = match d.variants with [ v ] -> v.fields | _ -> invalid_arg "Records.fields"
let labels d = List.map (fun l -> l.label) (Option.get d.record)
let tag d = (List.hd d.variants).variant
let projection d i = Text.indexed "field" i ^ d.data_name

(* The condition that every integer in a record fits. *)
let validity d = if List.mem int (fields d) then Some ("fits₀" ^ d.data_name) else None

let supported layouts t = find layouts t <> None || Fragment.value t

(* The records that a function uses, in the order in which it mentions them. *)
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
  let add found t = match find layouts t with Some d when not (List.memq d found) -> found @ [ d ] | _ -> found in
  List.fold_left add [] (List.map Fragment.element (f.inputs @ [ f.output ]) @ body)

(* A function for each field, and the condition for each record that is returned or stored. *)
let definitions layouts functions =
  let add found d = if List.memq d found then found else found @ [ d ] in
  let records = List.fold_left add [] (List.concat_map (used layouts) functions) in
  let bounded =
    List.concat_map (fun f ->
      Fragment.element f.output :: List.map Fragment.element (List.filter Fragment.array f.inputs)) functions in
  let define d =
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
  List.concat_map define records
