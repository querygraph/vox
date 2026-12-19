open Typedtree

let fail loc fmt =
  let p = loc.Location.loc_start in
  Printf.ksprintf (fun msg ->
    failwith (Printf.sprintf "%s:%d:%d: %s" p.pos_fname p.pos_lnum
                (p.pos_cnum - p.pos_bol + 1) msg)) fmt

let span (loc : Location.t) =
  let point (p : Lexing.position) =
    `List [`Int p.pos_lnum; `Int (p.pos_cnum - p.pos_bol)] in
  `List [point loc.loc_start; point loc.loc_end]

let binder pat =
  match pat.pat_desc with
  | Tpat_var {id;_} when pat.pat_extra = [] -> id
  | _ -> fail pat.pat_loc "expected a simple binding"

let stdlib = Path.Pident (Ident.create_persistent "Stdlib")

let exported structure name =
  let exports = List.filter_map (function
    | Types.Sig_value (id,desc,Exported) when Ident.name id = name ->
        Some (id,desc.val_uid)
    | _ -> None) structure.str_type in
  let id,uid = match exports with
    | [x] -> x
    | _ -> failwith ("missing or ambiguous export " ^ name) in
  let find item = match item.str_desc with
    | Tstr_value (Nonrecursive,[{vb_pat={pat_desc=Tpat_var p;_};vb_expr;_}])
        when Ident.same id p.id && Shape.Uid.equal uid p.uid -> Some vb_expr
    | _ -> None in
  match List.find_map find structure.str_items with
  | Some impl -> id,uid,impl
  | None -> failwith ("no direct implementation for " ^ name)
