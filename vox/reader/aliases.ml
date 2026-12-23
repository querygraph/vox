(* A second name for a type, as in [type size = int], is replaced by what it stands for before
   anything else is read. Neither the reader nor AnTT ever sees one. *)
open Typedtree

type t = (Path.t * Types.type_expr list * Types.type_expr) list

let alias d =
  match d.typ_kind,d.typ_manifest,d.typ_private,d.typ_cstrs with
  | Ttype_abstract,Some ty,Public,[] -> Some ty.ctyp_type
  | _ -> None

let own ds : t =
  let entry d = Option.map (fun ty -> Path.Pident d.typ_id,List.map (fun (p,_) -> p.ctyp_type) d.typ_params,ty) (alias d) in
  List.filter_map entry ds

(* Those of a library, from its compiled interface. Inside it, the names of its types lack the unit. *)
let library file : t =
  let names,items = Submodules.exported file in
  let complete = Submodules.retype names in
  let rec entries item = match item,Submodules.compiled item with
    | Types.Sig_type (id,({type_kind=Type_abstract _;type_manifest=Some ty;type_private=Public;_} as d),_,_),_ ->
        complete ty;
        [Submodules.ty names (Path.Pident id),d.type_params,ty]
    | _,Module (_,items) -> List.concat_map entries items
    | _ -> [] in
  List.concat_map entries items

(* Types are graphs that the compiler can link, so one change reaches every use. *)
let iterator (aliases : t) =
  let seen = Hashtbl.create 64 in
  let rec visit ty =
    let id = Types.get_id ty in
    if not (Hashtbl.mem seen id) then begin
      Hashtbl.add seen id ();
      match Types.get_desc ty with
      | Tconstr (path,args,_) ->
          (match List.find_opt (fun (name,_,_) -> Path.same path name) aliases with
          | Some (_,params,meaning) ->
              let meaning = Ctype.apply Env.empty params meaning args in
              Types.link_type ty meaning;
              visit meaning
          | None -> List.iter visit args)
      | _ -> Btype.iter_type_expr visit ignore ty
    end in
  let super = Tast_iterator.default_iterator in
  {super with
   expr=(fun self e -> visit e.exp_type; super.expr self e);
   pat=(fun self p -> visit p.pat_type; super.pat self p);
   typ=(fun self t -> visit t.ctyp_type; super.typ self t)}

let in_structure libraries items =
  let types item = match item.str_desc with Tstr_type (_,ds) -> ds | _ -> [] in
  match own (List.concat_map types items) @ libraries with
  | [] -> ()
  | aliases -> let i = iterator aliases in List.iter (i.structure_item i) items

let in_signature libraries items =
  let types item = match item.sig_desc with Tsig_type (_,ds) -> ds | _ -> [] in
  match own (List.concat_map types items) @ libraries with
  | [] -> ()
  | aliases -> let i = iterator aliases in List.iter (i.signature_item i) items
