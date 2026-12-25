(* The data fragment of a user module. Resolve paths here, while the
   compiler's identities are available. All type variables in an expression
   must have an owner in the enclosing signature. *)
open Typedtree
open Frontend

type family = {
  path : Path.t;
  name : string;
  arity : int;
  constructors : (string * int) list;
  labels : (string * Shape.Uid.t) list;
}

let builtins = [
  {path=Predef.path_bool; name="bool"; arity=0; labels=[]; constructors=["false",0; "true",0]};
  {path=Predef.path_int; name="int"; arity=0; labels=[]; constructors=[]};
  {path=Predef.path_char; name="char"; arity=0; labels=[]; constructors=[]};
  {path=Predef.path_string; name="string"; arity=0; labels=[]; constructors=[]};
  {path=Predef.path_iarray; name="iarray"; arity=1; labels=[]; constructors=[]};
  {path=Predef.path_list; name="list"; arity=1; labels=[]; constructors=["[]",0; "::",2]};
  {path=Predef.path_option; name="option"; arity=1; labels=[]; constructors=["None",0; "Some",1]};
  {path=Frontend.path ["result"]; name="result"; arity=2; labels=[]; constructors=["Ok",1; "Error",1]};
  {path=Predef.path_unit; name="unit"; arity=0; labels=[]; constructors=["()",0]};
]

(* The standard library has a second name for some of them. *)
let canonical p =
  let same (name,_) = Path.same p (Frontend.path [name;"t"]) in
  match List.find_opt same ["Int",Predef.path_int; "Char",Predef.path_char; "String",Predef.path_string] with
  | Some (_,path) -> path
  | None -> p

let constant path ty =
  match Types.get_desc ty with
  | Types.Tconstr (p,[],_) -> Path.same (canonical p) path
  | _ -> false

let family families loc path =
  let path = canonical path in
  match List.find_opt (fun f -> Path.same f.path path) families with
  | Some f -> f
  | None -> fail loc "unsupported type %s in a pure module" (Path.name path)

type scope = {
  families : family list;
  providers : string list;
  mutable params : int list;
}

let scope ?(providers=[]) families = {families; providers; params=[]}
let arity s = List.length s.params

let library providers path =
  List.exists (fun name -> Path.same path (Path.Pident (Ident.create_persistent name))) providers

(* Opening a library only changes how names are written. The compiler has resolved them. *)
let opens providers m =
  match m.mod_desc with Tmod_ident (path,_) -> library providers path | _ -> false

(* The name of a type that belongs to a library, with the unit in front. Reading the library's
   signature has checked its declaration. It is the same in a .cmti and a .cmt. *)
let foreign s = function
  | Path.Pdot (base,name) when library s.providers base -> Some (Path.name base ^ "." ^ name)
  | _ -> None

let constructor s loc (desc : Data_types.constructor_description) args =
  let path = Data_types.cstr_res_type_path desc in
  let name = desc.cstr_name in
  let family,arity = match foreign s path with
    | Some family -> family,if desc.cstr_inlined = None then Some desc.cstr_arity else None
    | None -> let f = family s.families loc path in f.name,List.assoc_opt name f.constructors in
  if arity <> Some (List.length args) then
    fail loc "unexpected constructor %s of %s" name family;
  ["family",`String family; "name",`String (if name = "()" then "unit_value" else name); "args",`List args]

let pool_type path =
  Path.same path (Protocol.module_path "Aurox" "Parallel.pool") ||
  Path.same path (Protocol.module_path "Aurox__Parallel" "pool")

let rec read ?(introduce=false) ?(callback=false) s loc ty : Reader_json.t =
  let field = read ~introduce s loc in
  match Types.get_desc ty with
  | Tvar _ ->
      let id = Types.get_id ty in
      let index = match List.find_index ((=) id) s.params with
        | Some n -> n
        | None when introduce ->
            let n = arity s in
            s.params <- s.params @ [id];
            n
        | None -> fail loc "write a type here, as in (x : int), because any type fits. An inner function needs one for each parameter" in
      `List [`String "param"; `Int index]
  | Tconstr (path,[],_) when callback && pool_type path ->
      `List [`String "capability"; `String "Aurox.Parallel.pool"]
  | Tconstr (path,args,_) when foreign s path <> None ->
      `List (`String "data" :: `String (Option.get (foreign s path)) :: List.map field args)
  | Tconstr (path,args,_) ->
      let f = family s.families loc path in
      if List.length args <> f.arity then fail loc "unexpected parameters to %s" f.name;
      if f.name = "iarray" && List.exists (constant Predef.path_char) args then
        fail loc "use a string instead of an array of characters";
      `List (`String "data" :: `String f.name :: List.map field args)
  | Tarrow ((Nolabel,_,_),a,b,_) when callback ->
      (* Only positional arguments, and no function among them. A function has a list of all its
         arguments and then its result. Number the variables in this order. *)
      let domain = match Types.get_desc a with
        | Tpoly (ty,[]) -> field ty
        | _ -> fail loc "expected a monomorphic callback argument" in
      let rest : Reader_json.t list = match Types.get_desc b with
        | Tarrow _ -> (match read ~introduce ~callback s loc b with `List (`String "arrow" :: parts) -> parts | _ -> assert false)
        | _ -> [field b] in
      `List (`String "arrow" :: domain :: rest)
  (* The compiler gives an omitted argument such a type. *)
  | Tpoly (ty,[]) -> read ~introduce ~callback s loc ty
  | Ttuple xs ->
      `List (`String "tuple" :: List.map field (Protocol.unlabelled loc xs))
  | _ -> fail loc "expected a type parameter, product or algebraic data type"

(* The type of a function that has one of its arguments already. *)
let applied : Reader_json.t -> Reader_json.t = function
  | `List [`String "arrow"; _; result] -> result
  | `List (`String "arrow" :: _ :: rest) -> `List (`String "arrow" :: rest)
  | _ -> invalid_arg "Pure_types.applied"

let option ty : Reader_json.t = `List [`String "data"; `String "option"; ty]

let signature s loc ty = read ~introduce:true s loc ty
let parameter s loc ty = read ~introduce:true ~callback:true s loc ty

let integer = constant Predef.path_int

(* The types whose values are compared as integers. *)
let ordered ty = integer ty || constant Predef.path_char ty

(* The name of a type whose constructors have no fields, bool included. *)
let enumeration s ty =
  match Types.get_desc ty with
  | Tconstr (path,[],_) ->
      let plain f = Path.same f.path path && f.constructors <> []
        && List.for_all (fun (_,arity) -> arity = 0) f.constructors in
      Option.map (fun f -> f.name) (List.find_opt plain s.families)
  | _ -> None

(* The constructor of a record. A record of a library has the one from its own declaration. *)
let record_name name =
  let own = match String.rindex_opt name '.' with
    | Some dot -> String.sub name (dot + 1) (String.length name - dot - 1)
    | None -> name in
  "Make_" ^ own

(* The type of a record with a field like [desc]. *)
let record_family s loc ty (desc : Data_types.label_description) =
  match Types.get_desc ty with
  | Tconstr (path,_,_) ->
      let f = match foreign s path with
        | Some name ->
            let labels = List.map (fun (l : Data_types.label_description) -> l.lbl_name,l.lbl_uid)
                (Array.to_list desc.lbl_all) in
            {path; name; arity=0; labels; constructors=[]}
        | None -> family s.families loc path in
      if f.labels = [] then fail loc "expected an immutable record";
      f
  | _ -> fail loc "expected an immutable record"

let label f loc (desc : Data_types.label_description) =
  let name = desc.lbl_name in
  let wrong () = fail loc "unexpected field %s in %s" name f.name in
  if not (Path.same (Data_types.lbl_res_type_path desc) f.path)
     || desc.lbl_mut <> Types.Immutable then wrong ();
  match List.nth_opt f.labels desc.lbl_pos with
  | Some (key,uid) when name = key && Shape.Uid.equal uid desc.lbl_uid ->
      desc.lbl_pos
  | _ -> wrong ()

let shape f =
  ["family",`String f.name; "name",`String (record_name f.name);
   "width",`Int (List.length f.labels)]

(* What the others of its group need to know about a type, before anyone reads its fields. *)
let head families d =
  let name = d.typ_name.txt in
  (* From here on a type of the module and a built-in one differ only by name. *)
  if name <> "result" && List.exists (fun f -> f.name = name) builtins then
    fail d.typ_loc "choose another name for this type, because %s is built in" name;
  let fields c = match c.cd_args,c.cd_vars,c.cd_res with
    | Cstr_tuple fields,[],None -> fields
    | Cstr_record _,_,_ ->
        fail c.cd_loc "give %s its parts without names, as in %s of int * bool, or a record type of its own" c.cd_name.txt c.cd_name.txt
    | _ -> fail c.cd_loc "expected positional constructor fields without constraints" in
  let constructors,labels = match d.typ_kind,d.typ_manifest,d.typ_private,d.typ_cstrs with
    | Ttype_variant (_::_ as cs),None,Public,[] -> cs,[]
    | Ttype_record (_::_ as ls),None,Public,[] -> [],ls
    | _ -> fail d.typ_loc "expected a public variant or immutable record" in
  let f = {path=Pident d.typ_id; name; arity=List.length d.typ_params;
           constructors=List.map (fun c -> c.cd_name.txt, List.length (fields c)) constructors;
           labels=List.map (fun l -> l.ld_name.txt, l.ld_uid) labels} in
  (* A module can have a [result] of its own instead. *)
  let families = List.filter (fun f -> name <> "result" || f.name <> name) families in
  f :: families,(f,d,constructors,labels,fields)

let body ?providers families group (f,d,constructors,labels,fields) =
  let name = f.name in
  let s = scope ?providers families in
  List.iter (fun (p,_) ->
    match Types.get_desc p.ctyp_type with
    | Tvar _ -> ignore (signature s p.ctyp_loc p.ctyp_type)
    | _ -> fail p.ctyp_loc "expected an ordinary type parameter") d.typ_params;
  if arity s <> f.arity then fail d.typ_loc "expected distinct type parameters";
  (* The type can be in a list, an option or a tuple of its own definition, but not in an array. *)
  let rec inside ty = match Types.get_desc ty with
    | Tconstr (path,_,_) when List.exists (Path.same path) group -> true
    | _ -> List.exists inside (parts ty)
  and parts ty = let found = ref [] in Btype.iter_type_expr (fun ty -> found := ty :: !found) ignore ty; !found in
  let read s loc ty =
    let rec check ty = match Types.get_desc ty with
      | Tconstr (path,args,_) when List.exists (Path.same path) group && List.exists inside args ->
          fail loc "%s is inside itself here. Vox can only check it with the same arguments everywhere" name
      | Tconstr (path,args,_) when Path.same path Predef.path_iarray && List.exists inside args ->
          fail loc "%s is inside an array here. Vox can only check a type with a list, an option or a tuple of itself" name
      | _ -> List.iter check (parts ty) in
    check ty;
    read s loc ty in
  let member name fields loc =
    `Assoc ["name",`String name; "fields",`List fields; "span",span loc] in
  let variant c =
    let field arg = read s arg.ca_loc arg.ca_type.ctyp_type in
    member c.cd_name.txt (List.map field (fields c)) c.cd_loc in
  let record l = match l.ld_mutable,l.ld_type.ctyp_desc with
    | Types.Immutable,Ttyp_poly ([],ty) -> read s l.ld_loc ty.ctyp_type
    | _ -> fail l.ld_loc "expected an immutable field without explicit polymorphism" in
  let describe l =
    `Assoc ["name",`String l.ld_name.txt; "span",span l.ld_loc;
            "uid",`String (Format.asprintf "%a" Shape.Uid.print l.ld_uid)] in
  let choices,metadata = match labels with
    | [] -> List.map variant constructors,[]
    | _ -> [member (record_name name) (List.map record labels) d.typ_loc],
           ["labels",`List (List.map describe labels)] in
  `Assoc (["kind",`String "data"; "name",`String name; "arity",`Int f.arity;
             "span",span d.typ_loc; "constructors",`List choices] @ metadata)

(* The declarations of one group. A second name for a type has none of its own. *)
let declarations ?providers families ds =
  let add (families,codes) ds =
    let ds = List.filter (fun d -> Aliases.alias d = None) ds in
    let families,heads = List.fold_left_map head families ds in
    let group = List.map (fun (f,_,_,_,_) -> f.path) heads in
    families,codes @ List.map (body ?providers families group) heads in
  List.fold_left add (families,[]) (Type_groups.sort ds)
