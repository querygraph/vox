(* The reader resolved the fields of every record. Check that they fit the declarations. *)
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
