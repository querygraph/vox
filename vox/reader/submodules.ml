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
  mutable values : (Path.t * Ident.t) list;  (* The last one of a name comes first. *)
  mutable types : (Path.t * Ident.t) list;
  mutable modules : (Path.t * Path.t) list;  (* Other names, as in [module C = Char]. *)
}

let lookup path table = Option.map snd (List.find_opt (fun (other,_) -> Path.same path other) table)

(* The path without other names for modules. *)
let rec direct names path =
  let path = match path with Path.Pdot (base,name) -> Path.Pdot (direct names base,name) | p -> p in
  match lookup path names.modules with Some p -> direct names p | None -> path

let value names path = lookup (direct names path) names.values
let ty names path = lookup (direct names path) names.types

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

(* Both ways to write each name: inside its module and outside of it. *)
let collect names items =
  let rec visit prefix outside item =
    let add id = Ident.create_local (join prefix (Ident.name id)) in
    let both id = Path.Pident id :: List.map (fun base -> Path.Pdot (base,Ident.name id)) outside in
    match item.str_desc with
    | Tstr_module {mb_id=Some id;mb_expr;_} when other_name mb_expr <> None ->
        names.modules <- List.map (fun p -> p,Option.get (other_name mb_expr)) (both id) @ names.modules
    | Tstr_module {mb_id=Some id;mb_expr;_} ->
        List.iter (visit (prefix @ [Ident.name id]) (both id)) (contents mb_expr)
    | Tstr_module mb -> fail mb.mb_loc "give this module a name"
    | _ when prefix = [] -> ()
    | Tstr_value (_,bindings) ->
        let value id = let fresh = add id in names.values <- List.map (fun p -> p,fresh) (both id) @ names.values in
        List.iter (fun b -> List.iter value (pat_bound_idents b.vb_pat)) bindings
    | Tstr_type (_,ds) ->
        let ty d =
          let fresh = add d.typ_id in
          (* A type may be read again after its paths have changed. *)
          names.types <- List.map (fun p -> p,fresh) (Path.Pident fresh :: both d.typ_id) @ names.types in
        List.iter ty ds
    | _ -> () in
  List.iter (visit [] []) items

(* Types are graphs that the compiler can link, so one change reaches every use. *)
let retype names =
  let seen = Hashtbl.create 64 in
  let rec visit t =
    let id = Types.get_id t in
    if not (Hashtbl.mem seen id) then begin
      Hashtbl.add seen id ();
      (match Types.get_desc t with
      | Tconstr (path,args,_) ->
          let own = match ty names path with Some id -> Path.Pident id | None -> direct names path in
          if not (Path.same own path) then Types.set_type_desc t (Tconstr (own,args,ref Types.Mnil))
      | _ -> ());
      Btype.iter_type_expr visit ignore t
    end in
  visit

(* A contract names a function by a path that the compiler hasn't seen. *)
let rule names prefix (a : Parsetree.attribute) =
  let known name = List.exists (fun (_,id) -> Ident.name id = name) names.values in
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
  let path p = match value names p with Some id -> Path.Pident id | None -> direct names p in
  (* A constructor gets the module of its type. *)
  let constructor (d : Data_types.constructor_description) =
    let owner = Option.map Ident.name (ty names (Data_types.cstr_res_type_path d)) in
    visit d.cstr_res;
    List.iter (fun (a : Types.constructor_argument) -> visit a.ca_type) d.cstr_args;
    match owner with Some ty -> {d with cstr_name=beside ty d.cstr_name} | None -> d in
  let label (d : Data_types.label_description) = visit d.lbl_res; visit d.lbl_arg in
  let expr self e =
    visit e.exp_type;
    let e = super.expr self e in
    match e.exp_desc with
    | Texp_ident ({path=p;_} as i) -> {e with exp_desc=Texp_ident {i with path=path p}}
    | Texp_construct (name,d,repr,args,mode) -> {e with exp_desc=Texp_construct (name,constructor d,repr,args,mode)}
    | Texp_field {label=d;_} -> label d; e
    | Texp_record {fields;_} -> Array.iter (fun (d,_,_) -> label d) fields; e
    (* The paths inside say where each name comes from. *)
    | Texp_open ({open_expr={mod_desc=Tmod_ident _;_};_},e) -> e
    | _ -> e in
  let pat (type k) self (p : k general_pattern) : k general_pattern =
    visit p.pat_type;
    let p = super.pat self p in
    match p.pat_desc with
    | Tpat_construct (name,d,args,ty,extra) -> {p with pat_desc=Tpat_construct (name,constructor d,args,ty,extra)}
    | Tpat_record (fields,_,_) -> List.iter (fun (_,d,_) -> label d) fields; p
    | _ -> p in
  let typ self t =
    visit t.ctyp_type;
    let t = super.typ self t in
    match t.ctyp_desc with
    | Ttyp_constr (p,name,args) ->
        let p = match ty names p with Some id -> Path.Pident id | None -> direct names p in
        {t with ctyp_desc=Ttyp_constr (p,name,args)}
    | _ -> t in
  {super with expr; pat; typ}

let flatten items =
  if not (List.exists (fun item -> match item.str_desc with Tstr_module _ -> true | _ -> false) items) then items
  else begin
    let names = {values=[]; types=[]; modules=[]} in
    collect names items;
    let mapper = mapper names in
    let renamed table id = Option.value (lookup (Path.Pident id) table) ~default:id in
    let rec lift prefix item =
      match item.str_desc with
      | Tstr_modtype _ -> []
      | Tstr_module {mb_expr;_} when other_name mb_expr <> None -> []
      | Tstr_module {mb_id=Some id;mb_expr;_} -> List.concat_map (lift (prefix @ [Ident.name id])) (contents mb_expr)
      | Tstr_open {open_expr={mod_desc=Tmod_ident (p,_);_};_} when own p -> []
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
          | Tstr_type (flag,ds) ->
              let declaration d =
                let id = renamed names.types d.typ_id in
                let constructor c = {c with cd_name={c.cd_name with txt=beside (Ident.name id) c.cd_name.txt}} in
                let typ_kind = match d.typ_kind with Ttype_variant cs -> Ttype_variant (List.map constructor cs) | kind -> kind in
                {d with typ_id=id; typ_name={d.typ_name with txt=Ident.name id}; typ_kind} in
              {item with str_desc=Tstr_type (flag,List.map declaration ds)}
          | _ -> item]
    and own path =
      let path = direct names path in
      let within (p,_) = match p with Path.Pdot (base,_) -> Path.same base path | _ -> false in
      List.exists within names.values || List.exists within names.types in
    List.concat_map (lift []) items
  end
