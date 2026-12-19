(* The public contracts share a small language of types. Each value
   declaration binds at most one type variable, with a fresh name. *)
open Typedtree
open Frontend

type shape =
  | Atom of Path.t
  | Element
  | Iarray of shape
  | Bounds
  | Arrow of Types.arg_label * shape * shape

let int = Atom Predef.path_int
let ( @-> ) a b = Arrow (Nolabel,a,b)
let grain result = Arrow (Labelled "grain",int,result)
let config result = Arrow (Labelled "jobs",int,grain (int @-> result))

let value name expected item =
  let element = ref None in
  let rec matches ty shape = match ty.ctyp_desc,shape with
    | Ttyp_constr (actual,_,[]),Atom p -> Path.same p actual
    | Ttyp_var (Some a,None),Element ->
        (match !element with None -> element := Some a; true | Some b -> a = b)
    | Ttyp_constr (p,_,[t]),Iarray s -> Path.same p Predef.path_iarray && matches t s
    | Ttyp_unboxed_tuple [None,a;None,b],Bounds -> matches a int && matches b int
    | Ttyp_arrow (l,a,_,b,_),Arrow (label,x,y) -> l = label && matches a x && matches b y
    | _ -> false in
  match item.sig_desc with
  | Tsig_value v when v.val_name.txt = name && v.val_prim = [] && matches v.val_desc expected -> ()
  | _ -> fail item.sig_loc "unexpected type or binding for %s" name

let range_map = config ((int @-> int @-> Element) @-> Iarray Element)

let ranges declaration =
  match declaration.mtd_type with
  | Some {mty_desc=Tmty_signature {sig_items=[v];_};_} when declaration.mtd_name.txt = "S" ->
      value "map_ranges" range_map v;
      Path.Pident declaration.mtd_id
  | _ -> fail declaration.mtd_loc "expected Scheduler.S.map_ranges"

let scheduler s =
  let matches ty name item =
    match item.sig_desc with
    | Tsig_module {md_name={txt=Some n;_};md_type={mty_desc=Tmty_ident (p,_);_};_}
      when n = name && Path.same p ty -> ()
    | _ -> fail item.sig_loc "expected Scheduler.%s : S" name in
  match s.sig_items with
  | [{sig_desc=Tsig_modtype declaration;_};fresh;pooled;map] ->
      let ty = ranges declaration in
      matches ty "Fresh" fresh;
      matches ty "Pooled" pooled;
      let pool = Atom (Protocol.module_path "Aurox" "Parallel.pool") in
      value "map" (Arrow (Optional "pool",pool,range_map)) map
  | _ -> failwith "unexpected Scheduler interface"

let parallel s =
  let public = List.filter (fun item -> match item.sig_desc with
    | Tsig_attribute {attr_name={txt="ocaml.text";_};_} -> false
    | _ -> true) s.sig_items in
  match public with
  | [decl;capacity;with_pool;init;chunks;range] ->
      let pool = match decl.sig_desc with
        | Tsig_type (_, [{typ_id;typ_name={txt="pool";_};typ_params=[];typ_manifest=None;
                         typ_kind=Ttype_abstract;typ_cstrs=[];_}]) -> Atom (Path.Pident typ_id)
        | _ -> fail decl.sig_loc "expected an abstract pool" in
      value "capacity" int capacity;
      value "with_pool" ((pool @-> Element) @-> Element) with_pool;
      value "init" (Arrow (Optional "pool",pool,config ((int @-> Element) @-> Iarray Element))) init;
      value "chunks" (grain (int @-> int)) chunks;
      value "range" (grain (int @-> int @-> Bounds)) range
  | _ -> failwith "unexpected Parallel interface"
