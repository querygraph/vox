(* The contents of a submodule, as if they stood at the top level. [Color.next] is then called
   [Color·next]. No OCaml name has such a dot, so nothing else can have this name. The compiler has
   resolved every path, so only the paths change: [next] inside the module and [Color.next]
   outside it. Nothing else in the reader sees a submodule. *)
open Typedtree
open Frontend

let join prefix name = String.concat "·" (prefix @ [name])

(* A name in the same module as another one that is written like this. *)
let beside other name = match List.rev (Str.split_delim (Str.regexp_string "·") other) with
  | _ :: prefix -> join (List.rev prefix) name
  | [] -> name

type names = {
  mutable values : (Path.t * Path.t) list;  (* The last one of a name comes first. *)
  mutable types : (Path.t * Path.t) list;
  mutable modules : (Path.t * Path.t) list;  (* Other names, as in [module C = Char]. *)
  units : string list;  (* The libraries. *)
}

let lookup path table = Option.map snd (List.find_opt (fun (other,_) -> Path.same path other) table)

(* The path without other names for modules. *)
let rec direct names path =
  let path = match path with Path.Pdot (base,name) -> Path.Pdot (direct names base,name) | p -> p in
  match lookup path names.modules with Some p -> direct names p | None -> path

let library unit = Path.Pident (Ident.create_persistent unit)

(* The library that a path starts with, and the names after it. *)
let origin names path =
  let rec parts inner = function
    | Path.Pident _ as p when List.exists (fun unit -> Path.same p (library unit)) names.units -> Some (p,inner)
    | Path.Pdot (base,name) -> parts (name :: inner) base
    | _ -> None in
  parts [] path

(* [Shade.Color.next] is [Color·next] of the library [Shade]. *)
let resolve names table path =
  let path = direct names path in
  match lookup path table,origin names path with
  | Some own,_ -> own
  | None,Some (unit,(_ :: _ as inner)) -> Path.Pdot (unit,String.concat "·" inner)
  | None,_ -> path
let value names path = resolve names names.values path
let ty names path = resolve names names.types path

(* What an item defines, whether it is in an implementation, a signature or a compiled interface. *)
type 'item definition =
  | Values of Ident.t list
  | Types of Ident.t list
  | Module of Ident.t * 'item list
  | Other_name of Ident.t * Path.t
  | Nothing

(* Both ways to write each name: inside its module and outside of it. [make] gives the new path. *)
let collect ?unit names define make items =
  let rec visit prefix outside item =
    let both id = Path.Pident id :: List.map (fun base -> Path.Pdot (base,Ident.name id)) outside in
    let add table id = match make prefix (Ident.name id) with
      | Some path -> List.map (fun p -> p,path) (path :: both id) @ table
      | None -> table in
    match define item with
    | Values ids -> names.values <- List.fold_left add names.values ids
    | Types ids -> names.types <- List.fold_left add names.types ids
    | Module (id,items) ->
        let paths = both id in
        (* A client writes the whole path of a library's module. *)
        if unit <> None then names.modules <- (Path.Pident id,List.nth paths (List.length paths - 1)) :: names.modules;
        List.iter (visit (prefix @ [Ident.name id]) paths) items
    | Other_name (id,path) -> names.modules <- List.map (fun p -> p,path) (both id) @ names.modules
    | Nothing -> () in
  List.iter (visit [] (Option.to_list unit)) items

(* At the top level of a file, every name stays. *)
let inner prefix name = if prefix = [] then None else Some (Path.Pident (Frontend.variable (join prefix name)))

let rec other_name m =
  match m.mod_desc with
  | Tmod_ident (p,_) -> Some p
  | Tmod_constraint (m,_,Tmodtype_implicit,_) -> other_name m
  | _ -> None

let rec contents m =
  match m.mod_desc with
  | Tmod_structure s -> s.str_items
  | Tmod_constraint (m,_,_,_) -> contents m
  | _ -> fail m.mod_loc "write this module out with struct and end"

let implementation item =
  match item.str_desc with
  | Tstr_module {mb_id=Some id;mb_expr;_} ->
      (match other_name mb_expr with Some p -> Other_name (id,p) | None -> Module (id,contents mb_expr))
  | Tstr_module mb -> fail mb.mb_loc "give this module a name"
  | Tstr_value (_,bindings) -> Values (List.concat_map (fun b -> pat_bound_idents b.vb_pat) bindings)
  | Tstr_type (_,ds) -> Types (List.map (fun d -> d.typ_id) ds)
  | _ -> Nothing

let signature item =
  match item.sig_desc with
  | Tsig_module {md_id=Some id;md_type;_} ->
      (match md_type.mty_desc with
      | Tmty_signature s -> Module (id,s.sig_items)
      | Tmty_alias (p,_) -> Other_name (id,p)
      | _ -> fail md_type.mty_loc "write this signature out with sig and end")
  | Tsig_value v -> Values [v.val_id]
  | Tsig_type (_,ds) -> Types (List.map (fun d -> d.typ_id) ds)
  | _ -> Nothing

let compiled = function
  | Types.Sig_value (id,_,_) -> Values [id]
  | Sig_type (id,_,_,_) -> Types [id]
  | Sig_module (id,_,{md_type=Mty_signature items;_},_,_) -> Module (id,items)
  | Sig_module (id,_,{md_type=Mty_alias p;_},_,_) -> Other_name (id,p)
  | _ -> Nothing

let interface file = (Cmi_format.read_cmi file).cmi_sign

(* The names of a compiled signature as other files see them. *)
let outside unit_name items =
  let names = {values=[]; types=[]; modules=[]; units=[unit_name]} in
  let unit = library unit_name in
  collect ~unit names compiled (fun prefix name -> Some (Path.Pdot (unit,join prefix name))) items;
  names
let exported (unit_name,file) = outside unit_name (fst (interface file))

(* The names in a file that uses these libraries. *)
let start libraries =
  let others library =
    let names = exported library in
    let full = function Path.Pdot _ as p,other -> Some (p,direct names other) | _ -> None in
    List.filter_map full names.modules in
  {values=[]; types=[]; modules=List.concat_map others libraries; units=List.map fst libraries}

(* The same for a signature that uses other libraries. *)
let seen ~libraries unit_name items =
  let own = outside unit_name items and others = start libraries in
  {own with modules=own.modules @ others.modules; units=own.units @ others.units}

(* Types are graphs that the compiler can link, so one change reaches every use. *)
let replace own =
  let seen = Hashtbl.create 64 in
  let rec visit t =
    let id = Types.get_id t in
    if not (Hashtbl.mem seen id) then begin
      Hashtbl.add seen id ();
      (match Types.get_desc t with
      | Tconstr (path,args,_) ->
          let own = own path in
          if not (Path.same own path) then Types.set_type_desc t (Tconstr (own,args,ref Types.Mnil))
      | _ -> ());
      Btype.iter_type_expr visit ignore t
    end in
  visit

let retype names = replace (ty names)
let rename types = replace (fun path -> Option.value (lookup path types) ~default:path)

(* A contract names a function by a path that the compiler hasn't seen. *)
let rule names prefix (a : Parsetree.attribute) =
  let known name = List.exists (fun (_,path) -> Path.last path = name) names.values in
  let rec inside prefix parts =
    let name = join prefix (String.concat "·" parts) in
    if known name then Some name
    else match List.rev prefix with [] -> None | _ :: outer -> inside (List.rev outer) parts in
  match a.attr_payload with
  | PStr [{pstr_desc=Pstr_eval ({pexp_desc=Pexp_ident ({txt;_} as name);_} as e,attributes);_} as item] when Markers.vox a ->
      (match inside prefix (Longident.flatten txt) with
      | Some found ->
          let e = {e with pexp_desc=Pexp_ident {name with txt=Longident.Lident found}} in
          {a with attr_payload=PStr [{item with pstr_desc=Pstr_eval (e,attributes)}]}
      | None -> a)
  | _ -> a

let mapper names =
  let visit = retype names in
  let super = Tast_mapper.default in
  (* A constructor gets the module of its type. *)
  let constructor (d : Data_types.constructor_description) =
    let owner = Path.last (ty names (Data_types.cstr_res_type_path d)) in
    visit d.cstr_res;
    List.iter (fun (a : Types.constructor_argument) -> visit a.ca_type) d.cstr_args;
    {d with cstr_name=beside owner d.cstr_name} in
  let label (d : Data_types.label_description) = visit d.lbl_res; visit d.lbl_arg in
  let expr self e =
    visit e.exp_type;
    let e = super.expr self e in
    match e.exp_desc with
    | Texp_ident ({path=p;_} as i) -> {e with exp_desc=Texp_ident {i with path=value names p}}
    | Texp_construct (name,d,repr,args,mode) -> {e with exp_desc=Texp_construct (name,constructor d,repr,args,mode)}
    | Texp_field {label=d;_} -> label d; e
    | Texp_record {fields;_} -> Array.iter (fun (d,_,_) -> label d) fields; e
    (* The paths inside say where each name comes from. *)
    | Texp_open ({open_expr={mod_desc=Tmod_ident _;_};_},e) -> e
    | _ -> e in
  let pat (type k) self (p : k general_pattern) : k general_pattern =
    visit p.pat_type;
    let p = super.pat self p in
    let p = {p with pat_extra=List.filter (function Tpat_open _,_,_ -> false | _ -> true) p.pat_extra} in
    match p.pat_desc with
    | Tpat_construct (name,d,args,ty,extra) -> {p with pat_desc=Tpat_construct (name,constructor d,args,ty,extra)}
    | Tpat_record (fields,_,_) -> List.iter (fun (_,d,_) -> label d) fields; p
    | _ -> p in
  let typ self t =
    visit t.ctyp_type;
    let t = super.typ self t in
    match t.ctyp_desc with
    | Ttyp_constr (p,name,args) ->
        {t with ctyp_desc=Ttyp_constr (ty names p,name,args)}
    | _ -> t in
  {super with expr; pat; typ}

let renamed table id = match lookup (Path.Pident id) table with Some (Path.Pident id) -> id | _ -> id

let declaration names d =
  let id = renamed names.types d.typ_id in
  let constructor c = {c with cd_name={c.cd_name with txt=beside (Ident.name id) c.cd_name.txt}} in
  let typ_kind = match d.typ_kind with Ttype_variant cs -> Ttype_variant (List.map constructor cs) | kind -> kind in
  {d with typ_id=id; typ_name={d.typ_name with txt=Ident.name id}; typ_kind}

(* Is this a module whose contents have other names now? *)
let opened names path =
  let path = direct names path in
  let within (p,_) = match p with Path.Pdot (base,_) -> Path.same base path | _ -> false in
  List.exists within names.values || List.exists within names.types || origin names path <> None

(* Without a module or a library, nothing changes. The names are for the signature. *)
let flatten ~libraries items =
  let names = start libraries in
  let modules = List.exists (fun item -> match item.str_desc with Tstr_module _ -> true | _ -> false) items in
  if libraries = [] && not modules then names,items
  else begin
    collect names implementation inner items;
    let mapper = mapper names in
    let rec lift prefix item =
      match item.str_desc with
      | Tstr_modtype _ -> []
      | Tstr_open {open_expr={mod_desc=Tmod_ident (p,_);_};_} when opened names p -> []
      | _ ->
          match implementation item with
          | Module (id,items) -> List.concat_map (lift (prefix @ [Ident.name id])) items
          | Other_name _ -> []
          | _ ->
              let item = mapper.structure_item mapper item in
              [match item.str_desc with
              | Tstr_value (flag,bindings) ->
                  let binding b =
                    let vb_pat = match b.vb_pat.pat_desc with
                      | Tpat_var v -> {b.vb_pat with pat_desc=Tpat_var {v with id=renamed names.values v.id}}
                      | _ -> b.vb_pat in
                    {b with vb_pat; vb_attributes=List.map (rule names prefix) b.vb_attributes} in
                  {item with str_desc=Tstr_value (flag,List.map binding bindings)}
              | Tstr_type (flag,ds) -> {item with str_desc=Tstr_type (flag,List.map (declaration names) ds)}
              | _ -> item] in
    names,List.concat_map (lift []) items
  end

let functions items =
  let names item = match item.str_desc with Tstr_value (_,bs) -> List.concat_map (fun b -> pat_bound_idents b.vb_pat) bs | _ -> [] in
  List.map Ident.name (List.concat_map names items)
let types items = List.concat_map (fun item -> match item.str_desc with Tstr_type (_,ds) -> ds | _ -> []) items

(* The values that a file still offers under their names at its end, as [flatten] calls them. A
   later binding takes a name from an earlier one, whatever it looks like: a pattern, an external
   or an include. [names] are those of the same [flatten]. *)
let offered names items =
  let rec last items =
    let bound item = match item.str_desc with
      | Tstr_value (_,bindings) -> List.concat_map (fun b -> pat_bound_idents b.vb_pat) bindings
      | Tstr_primitive v -> [v.val_id]
      | Tstr_include {incl_type;_} -> List.filter_map (function Types.Sig_value (id,_,_) -> Some id | _ -> None) incl_type
      | _ -> [] in
    let later found id = (Ident.name id,id) :: List.remove_assoc (Ident.name id) found in
    let own = List.fold_left later [] (List.concat_map bound items) in
    let inside item = match implementation item with Module (_,items) -> last items | _ -> [] in
    List.map snd own @ List.concat_map inside items in
  List.map (fun id -> Path.Pident (renamed names.values id)) (last items)

(* A type that the signature hides, with its definition from the implementation. That can use
   types that the signature doesn't mention, so then all of them come first. *)
let reveal implementation items =
  let declared = List.concat_map (fun item -> match item.sig_desc with Tsig_type (_,ds) -> ds | _ -> []) items in
  let hides d = d.typ_kind = Ttype_abstract && (d.typ_manifest = None || d.typ_private = Private) in
  if not (List.exists hides declared) then items
  else begin
    let shown item = match item.str_desc with
      | Tstr_type (flag,ds) ->
          let public d = match List.find_opt (fun other -> Ident.same other.typ_id d.typ_id) declared with
            | Some other when not (hides other) -> other
            | _ -> d in
          Some {sig_desc=Tsig_type (flag,List.map public ds); sig_env=item.str_env; sig_loc=item.str_loc}
      | _ -> None in
    List.filter_map shown implementation @ List.filter (fun item -> match item.sig_desc with Tsig_type _ -> false | _ -> true) items
  end

(* The same for a signature. Its rules name functions of the [implementation], where the names are
   [inside]. A type is the same one in both. *)
let flatten_signature ~libraries ~inside ~implementation items =
  let names = start libraries in
  let own = List.map (fun d -> Ident.name d.typ_id,Path.Pident d.typ_id) (types implementation) in
  collect names signature inner items;
  let shared (path,ty) = path,Option.value (List.assoc_opt (Path.last ty) own) ~default:ty in
  let top item = match signature item with
    | Types ids -> List.filter_map (fun id -> Option.map (fun ty -> Path.Pident id,ty) (List.assoc_opt (Ident.name id) own)) ids
    | _ -> [] in
  names.types <- List.map shared names.types @ List.concat_map top items;
  let mapper = mapper names in
  let rec lift prefix item =
    match item.sig_desc with
    | Tsig_modtype _ -> []
    | Tsig_open {open_expr=path,_;_} when opened names path -> []
    | Tsig_attribute {attr_name={txt="ocaml.text";_};_} -> []
    | _ ->
        match signature item with
        | Module (id,items) -> List.concat_map (lift (prefix @ [Ident.name id])) items
        | Other_name _ -> []
        | _ ->
            let item = mapper.signature_item mapper item in
            [match item.sig_desc with
            | Tsig_value v ->
                let id = renamed names.values v.val_id in
                {item with sig_desc=Tsig_value {v with val_id=id; val_name={v.val_name with txt=Ident.name id};
                                                       val_attributes=List.map (rule inside prefix) v.val_attributes}}
            | Tsig_type (flag,ds) -> {item with sig_desc=Tsig_type (flag,List.map (declaration names) ds)}
            | _ -> item] in
  reveal implementation (List.concat_map (lift []) items)
