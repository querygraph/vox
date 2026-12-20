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
}

let builtins = [
  {path=Predef.path_bool; name="bool"; arity=0; constructors=["false",0; "true",0]};
  {path=Predef.path_int; name="int"; arity=0; constructors=[]};
  {path=Predef.path_iarray; name="iarray"; arity=1; constructors=[]};
  {path=Predef.path_list; name="list"; arity=1; constructors=["[]",0; "::",2]};
  {path=Predef.path_option; name="option"; arity=1; constructors=["None",0; "Some",1]};
]

let family families loc path =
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
  mutable params : int list;
}

let scope families = {families; params=[]}
let arity s = List.length s.params

let rec read ?(introduce=false) s loc ty : Yojson.Safe.t =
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
  | Tconstr (path,args,_) ->
      let f = family s.families loc path in
      if List.length args <> f.arity then fail loc "unexpected parameters to %s" f.name;
      `List (`String "data" :: `String f.name :: List.map field args)
  | Ttuple xs ->
      `List (`String "tuple" :: List.map field (Protocol.unlabelled loc xs))
  | _ -> fail loc "expected a type parameter, product or algebraic data type"

let signature s loc ty = read ~introduce:true s loc ty

let integer ty =
  match Types.get_desc ty with
  | Tconstr (path,[],_) -> Path.same path Predef.path_int
  | _ -> false

let enumeration s loc ty =
  match Types.get_desc ty with
  | Tconstr (path,[],_) ->
      let f = family s.families loc path in
      if f.constructors <> [] && List.for_all (fun (_,arity) -> arity = 0) f.constructors then f.name
      else fail loc "equality requires a variant without fields"
  | _ -> fail loc "equality requires bool or a closed enumeration"

let declaration families d =
  let name = d.typ_name.txt in
  let constructors = match d.typ_kind,d.typ_manifest,d.typ_private,d.typ_cstrs with
    | Ttype_variant (_::_ as cs),None,Public,[] -> cs
    | _ -> fail d.typ_loc "expected a public variant with ordinary constructors" in
  let fields c = match c.cd_args,c.cd_vars,c.cd_res with
    | Cstr_tuple fields,[],None -> fields
    | _ -> fail c.cd_loc "expected positional constructor fields without constraints" in
  let f = {path=Pident d.typ_id; name; arity=List.length d.typ_params;
           constructors=List.map (fun c -> c.cd_name.txt, List.length (fields c)) constructors} in
  let s = scope (f :: families) in
  List.iter (fun (p,_) ->
    match Types.get_desc p.ctyp_type with
    | Tvar _ -> ignore (signature s p.ctyp_loc p.ctyp_type)
    | _ -> fail p.ctyp_loc "expected an ordinary type parameter") d.typ_params;
  if arity s <> f.arity then fail d.typ_loc "expected distinct type parameters";
  let member c =
    let field arg = read s arg.ca_loc arg.ca_type.ctyp_type in
    `Assoc ["name",`String c.cd_name.txt; "fields",`List (List.map field (fields c));
            "span",span c.cd_loc] in
  f,`Assoc ["kind",`String "data"; "name",`String name; "arity",`Int f.arity;
           "span",span d.typ_loc; "constructors",`List (List.map member constructors)]
