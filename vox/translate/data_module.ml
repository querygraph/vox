open Program

type proof = { files : (string * string) list; targets : (string * string) list }

let reserved =
  List.concat_map (fun (a, b) -> [ a; b ]) (Spelling.types @ Spelling.constructors)
  @ [ "iarray"; "cond"; "not"; "yes"; "no"; "refl"; "Prim"; "Type"; "pub"; "abbrev"; "data"; "mod"; "where";
      "elim"; "use"; "from"; "mutual"; "record"; "axiom"; "infix"; "prefix"; "postfix"; "open" ]

(* Source names become AnTT names, so they must be simple and distinct. *)
let check_names ~file declarations =
  let seen = Hashtbl.create 64 in
  let take name = Hashtbl.replace seen name () in
  List.iter take reserved;
  List.iter (fun f -> take (Splits.claim f); take ("Goal_" ^ f.name)) (Splits.marked declarations);
  let simple name =
    let letter c = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') in
    name <> "" && letter name.[0]
    && String.for_all (fun c -> letter c || (c >= '0' && c <= '9') || c = '_') name in
  let declare (name, span) =
    if Hashtbl.mem seen name || not (simple name) then
      Issue.unsupported ~file span "choose a distinct, unreserved name for %s using letters, digits and _" name;
    take name in
  let names = function
    | Function_def f -> [ f.name, f.span ]
    | Data_type d -> (d.data_name, d.data_span) :: List.map (fun v -> v.variant, v.variant_span) d.variants in
  fun d -> List.iter declare (names d)

(* The reader resolved each field. Check it again against the declaration. *)
let check_records ~file declarations =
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

(* The statement of a claim. The author's proof takes the types as arguments. *)
let predicate ~functions f ~explicit =
  let variables = List.mapi (fun i _ -> Text.indexed "p" i) f.inputs in
  let parameter = Printf.sprintf (if explicit then "(%s : Type 0)" else "{%s : Type 0}") in
  let input name ty = Printf.sprintf "(%s : %s)" name (Spelling.ty ty) in
  let binders = List.map parameter (Spelling.parameters f.arity) @ List.map2 input variables f.inputs in
  let head name = Spelling.generic (Hashtbl.find functions name) in
  let head name = if Hashtbl.mem functions name then head name else Spelling.instance name (Spelling.parameters f.arity) in
  String.concat " → " (binders @ [ Splits.application f ~head variables ^ " ≡ true" ])

let goal ~functions f =
  let label = "Goal_" ^ f.name in
  Printf.sprintf "abbrev pub %s : Type %d\n%s = %s" label (min f.arity 1) label (predicate ~functions f ~explicit:true)

let proof ~functions f rows =
  let name = Splits.claim f in
  let generic = Spelling.instance name (Spelling.parameters f.arity) in
  let line row =
    let texts = List.map Splits.text row in
    let recursive = List.find_index (function Splits.Induction _ -> true | Value _ -> false) row in
    let children = match recursive with
      | Some i -> (match List.nth row i with Splits.Induction { children; _ } -> children | Value _ -> [])
      | None -> [] in
    let left head = String.concat " " (head :: texts) in
    let call child = Text.app generic (List.mapi (fun i t -> if Some i = recursive then child else t) texts) in
    match List.map call children with
    | [] -> left name ^ " = refl"
    | [ one ] -> Printf.sprintf "%s = Prim.simp %s" (left generic) one
    | calls -> Printf.sprintf "%s = Prim.simp %s" (left generic) (Text.product calls) in
  String.concat "\n" (Printf.sprintf "pub %s : %s" name (predicate ~functions f ~explicit:false) :: List.map line rows)

let code ~file ~cases ~manual declarations =
  let context = { Equations.file; functions = Hashtbl.create 16; compared = Equations.Names.empty } in
  let declare = check_names ~file declarations in
  check_records ~file declarations;
  let domains = Splits.enumerations declarations in
  let definition d =
    declare d;
    match d with
    | Data_type d -> [ Equations.data d ]
    | Function_def f ->
      let before = context.compared in
      let define f = Hashtbl.replace context.functions f.name f; Equations.func context f in
      let own = define f in
      let part = String.concat "\n\n" (own :: List.map define (Option.to_list f.gate)) in
      let needed = Equations.Names.elements (Equations.Names.diff context.compared before) in
      List.map (fun family -> Splits.compare family (List.assoc family domains)) needed @ [ part ] in
  let definitions = List.concat_map definition declarations in
  let functions = context.functions in
  let prove (f, rows) = match rows with None -> goal ~functions f | Some rows -> proof ~functions f rows in
  let proofs = List.map prove (Splits.proofs ~file ~budget:(ref cases) ~manual declarations) in
  let body = String.concat "\n\n" (definitions @ proofs) in
  let body = String.concat "\n\n" (Spelling.support body @ [ body ]) in
  let imports = Spelling.imports body in
  String.concat "\n\n" (List.filter (( <> ) "") [ imports; body ]) ^ "\n"

let required ~file (report : Decode.report) =
  let interface = Filename.remove_extension file ^ ".mli" in
  let law = function
    | Function_def { name; law = Some span; _ } -> Some ("law_" ^ name, (interface, span))
    | _ -> None in
  match report.signature with None -> [] | Some s -> List.filter_map law s.declarations

let translate ~file ~laws ~cases (report : Decode.report) =
  let declarations = Interface.visible ~file report in
  if report.libraries <> [] || Fragment.uses_machine declarations then None
  else begin
    let declarations = Interface.bind_data ~file declarations |> Conditions.prepare ~file in
    let manual = Laws.manual (Option.value laws ~default:"") in
    let code = code ~file ~cases ~manual declarations in
    let generated = List.map (fun f -> "Code." ^ Splits.claim f, f.name) (Splits.marked declarations) in
    let law_file = Filename.remove_extension file ^ ".antt" in
    let targets = Laws.targets ~file:law_file ~generated ~required:(required ~file report) laws declarations in
    Some { files = [ "Code.antt", code; "Lib.antt", Laws.main_module laws ]; targets }
  end
