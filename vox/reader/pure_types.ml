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

let constructor families loc desc args =
  let f = family families loc (Data_types.cstr_res_type_path desc) in
  let name = desc.Data_types.cstr_name in
  if List.assoc_opt name f.constructors <> Some (List.length args) then
    fail loc "unexpected constructor %s of %s" name f.name;
  ["family",`String f.name; "name",`String name; "args",`List args]

type scope = {
  families : family list;
  providers : string list;
  mutable params : int list;
}

let scope ?(providers=[]) families = {families; providers; params=[]}
let arity s = List.length s.params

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
        | None -> fail loc "type variable is absent from the function signature" in
      `List [`String "param"; `Int index]
  | Tconstr (path,[],_) when callback && pool_type path ->
      `List [`String "capability"; `String "Aurox.Parallel.pool"]
  | Tconstr (Path.Pdot (base,name),args,_)
    when List.exists (fun unit_name ->
        Path.same base (Path.Pident (Ident.create_persistent unit_name))) s.providers ->
      (* The name for an imported family is qualified in both .cmti
         and .cmt. It can only be consumed at a checked library call. *)
      let name = Path.name base ^ "." ^ name in
      `List (`String "data" :: `String name :: List.map field args)
  | Tconstr (path,args,_) ->
      let f = family s.families loc path in
      if List.length args <> f.arity then fail loc "unexpected parameters to %s" f.name;
      if f.name = "iarray" && List.exists (constant Predef.path_char) args then
        fail loc "use a string instead of an array of characters";
      `List (`String "data" :: `String f.name :: List.map field args)
  | Tarrow ((Nolabel,_,_),a,b,_) when callback ->
      (* Only a single positional argument. No function-valued fields
         or results. Number the domain variables before the codomain. *)
      let domain = match Types.get_desc a with
        | Tpoly (ty,[]) -> field ty
        | _ -> fail loc "expected a monomorphic callback argument" in
      `List [`String "arrow"; domain; field b]
  | Ttuple xs ->
      `List (`String "tuple" :: List.map field (Protocol.unlabelled loc xs))
  | _ -> fail loc "expected a type parameter, product or algebraic data type"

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

let record_name name = "Make_" ^ name

let record_family families loc ty =
  match Types.get_desc ty with
  | Tconstr (path,_,_) ->
      let f = family families loc path in
      if f.labels = [] then fail loc "expected an immutable record";
      f
  | _ -> fail loc "expected a local record type"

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

let declaration families d =
  let name = d.typ_name.txt in
  (* From here on a type of the module and a built-in one differ only by name. *)
  if List.exists (fun f -> f.name = name) builtins then
    fail d.typ_loc "choose another name for this type, because %s is built in" name;
  let fields c = match c.cd_args,c.cd_vars,c.cd_res with
    | Cstr_tuple fields,[],None -> fields
    | _ -> fail c.cd_loc "expected positional constructor fields without constraints" in
  let constructors,labels = match d.typ_kind,d.typ_manifest,d.typ_private,d.typ_cstrs with
    | Ttype_variant (_::_ as cs),None,Public,[] -> cs,[]
    | Ttype_record (_::_ as ls),None,Public,[] -> [],ls
    | _ -> fail d.typ_loc "expected a public variant or immutable record" in
  let f = {path=Pident d.typ_id; name; arity=List.length d.typ_params;
           constructors=List.map (fun c -> c.cd_name.txt, List.length (fields c)) constructors;
           labels=List.map (fun l -> l.ld_name.txt, l.ld_uid) labels} in
  let s = scope (f :: families) in
  List.iter (fun (p,_) ->
    match Types.get_desc p.ctyp_type with
    | Tvar _ -> ignore (signature s p.ctyp_loc p.ctyp_type)
    | _ -> fail p.ctyp_loc "expected an ordinary type parameter") d.typ_params;
  if arity s <> f.arity then fail d.typ_loc "expected distinct type parameters";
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
  f,`Assoc (["kind",`String "data"; "name",`String name; "arity",`Int f.arity;
             "span",span d.typ_loc; "constructors",`List choices] @ metadata)
