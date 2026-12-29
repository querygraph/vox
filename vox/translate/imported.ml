(* Use the types of another module, and functions on them, as if they were written above this
   one. A copy keeps its owner in its name, so [Shape.color] becomes [Shape_color] in the proof.
   The library's own claims are checked with the library. A copy only keeps the conditions on
   its callers. *)
open Program

(* [Shape.color] as [Shape], [color]. A name of this module has no owner. *)
let split name =
  match String.index_opt name '.' with
  | Some dot -> Some (String.sub name 0 dot, String.sub name (dot + 1) (String.length name - dot - 1))
  | None -> None

let foreign = Fragment.exists_type (function Data (name, _) -> split name <> None | _ -> false)

(* Does any type in the module belong to another one? *)
let mentions declarations =
  let func f = List.exists foreign (Fragment.types f) in
  let data d = List.exists (fun v -> List.exists foreign v.fields) d.variants in
  List.exists func (functions declarations) || List.exists data (data_types declarations)

(* The modules whose types this one uses, each with a declaration that does. *)
let units declarations =
  let rec units = function
    | Data (name, args) -> List.map fst (Option.to_list (split name)) @ List.concat_map units args
    | Arrow parts | Tuple parts -> List.concat_map units parts
    | Param _ | Capability _ -> [] in
  let of_declaration d =
    let types = match d with
      | Function_def f -> Fragment.types f
      | Data_type d -> List.concat_map (fun v -> v.fields) d.variants in
    List.map (fun u -> u, Interface.place d) (List.concat_map units types) in
  List.concat_map of_declaration declarations

type library = { unit_name : string; interface : declaration list; declarations : declaration list }

(* A field has one identifier in the interface and another in the implementation. *)
let field_uid library family index uid =
  let labels declarations =
    let same d = d.data_name = family in
    Option.bind (List.find_opt same (data_types declarations)) (fun d -> d.record) in
  match labels library.interface, labels library.declarations with
  | Some seen, Some own when index < List.length seen && (List.nth seen index).label_uid = uid -> (List.nth own index).label_uid
  | _ -> failwith (Printf.sprintf "%s.%s has another layout in the checked interface" library.unit_name family)

(* [owner] is the module of the declaration, if that is a library. Everything in a copy is shown
   [at] the place that needs it. *)
let rename ~libraries ~at owner : Rename.t =
  (* A library can declare its own [result]. *)
  let declares name l = Some l.unit_name = owner && List.exists (fun d -> d.data_name = name) (data_types l.declarations) in
  let builtin name = List.mem name builtin && not (List.exists (declares name) libraries) in
  let own name = match owner with Some o when not (builtin name) -> joined o name | _ -> name in
  let change name = match split name with Some (unit_name, name) -> joined unit_name name | None -> own name in
  let constructor _ (c : constructor) =
    let tag =
      match split c.family with
      | Some (unit_name, _) -> joined unit_name c.tag
      | None -> if builtin c.family then c.tag else own c.tag in
    { family = change c.family; tag } in
  let uid (record : constructor) index uid =
    match split record.family with
    | Some (unit_name, family) -> field_uid (List.find (fun l -> l.unit_name = unit_name) libraries) family index uid
    | None -> uid in
  { Rename.nothing with family = change; ty = Rename.named change; constructor; func = own; import = Some joined; uid;
    place = (if owner = None then Fun.id else fun _ -> at) }

(* Show a problem with the names that the author knows, such as [Shape.color]. *)
let explained imported prove =
  let names = Hashtbl.create 16 in
  let add owner name = if owner <> Some Standard.owner then Hashtbl.replace names name (native ~unit_name:"" owner name) in
  let declare = function
    | Function_def f -> add f.owner f.name
    | Data_type d -> add d.owner d.data_name; List.iter (fun v -> add d.owner v.variant) d.variants in
  List.iter declare imported;
  let word = Str.regexp "[A-Za-z]\\([A-Za-z0-9_']\\|·\\)*" in
  let readable text =
    let known text = let name = Str.matched_string text in Option.value (Hashtbl.find_opt names name) ~default:name in
    if imported = [] then text else Str.global_substitute word known text in
  try prove () with
  | Issue.Found i ->
    let observation (o : Issue.observation) = { o with note = readable o.note } in
    let replay (r : Issue.replay) = { r with observations = (fun () -> List.map observation (r.observations ())) } in
    let inputs = List.map (fun (name, value) -> name, readable value) i.inputs in
    let native = match i.native with Issue.Replay r -> Issue.Replay (replay r) | other -> other in
    raise (Issue.Found { i with message = readable i.message; inputs; native })

(* The names of functions and types that a declaration needs. *)
let needs d =
  let types ty = List.map (fun name -> `Data, name) (mentioned ty) in
  match d with
  | Data_type d -> List.concat_map (fun v -> List.concat_map types v.fields) d.variants
  | Function_def f ->
    let called e = match e.term with Call (name, _) | Function name -> Some (`Function, name) | _ -> None in
    List.map (fun (_, r) -> `Function, r.predicate) f.rules
    @ List.filter_map called (expressions f) @ List.concat_map types (Fragment.types f)

(* The first place where the module needs another one. *)
let first_use declarations =
  let used (e : expr) = foreign e.ty || match e.term with Import _ -> true | _ -> false in
  let place = function
    | Data_type d -> if List.exists (fun v -> List.exists foreign v.fields) d.variants then Some d.data_span else None
    | Function_def f ->
      match List.find_opt used (expressions f) with
      | Some e -> Some e.span
      | None -> if List.exists foreign (Fragment.types f) then Some f.span else None in
  match List.find_map place declarations with
  | Some span -> span
  | None -> Interface.place (List.hd declarations)

(* The part of the libraries that the module can reach, and the module itself. *)
let merge ~libraries client =
  let at = first_use client in
  let copy library =
    let r = rename ~libraries ~at (Some library.unit_name) in
    let owned = function
      | Data_type d ->
        let public = List.exists (fun s -> Interface.key s = (`Data, d.data_name)) library.interface in
        Data_type { d with owner = Some library.unit_name; data_public = public }
      | Function_def f ->
        (* Its callers look inside a copy, but a recursive function has only its rule. *)
        let rules = List.filter (fun (kind, _) -> kind = Requires || (f.recursive && kind = Ensures)) f.rules in
        Function_def { f with owner = Some library.unit_name; check = None; law = None; rules } in
    List.map (fun d -> Rename.declaration r (owned d)) library.declarations in
  let copies = List.concat_map copy libraries in
  let own = List.map (Rename.declaration (rename ~libraries ~at None)) client in
  let rec reach found = function
    | [] -> found
    | key :: rest when List.mem key found -> reach found rest
    | key :: rest ->
      match List.find_opt (fun d -> Interface.key d = key) copies with
      | Some d -> reach (key :: found) (needs d @ rest)
      | None -> reach found rest in
  let used = reach [] (List.concat_map needs own) in
  List.filter (fun d -> List.mem (Interface.key d) used) copies @ own
