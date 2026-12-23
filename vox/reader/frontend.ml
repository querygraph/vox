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

(* A new variable. The compiler numbered those of the file from zero, and two with the same name
   and number are the same one. So count from where no file gets to. *)
let variable =
  let last = ref (1 lsl 60) in
  fun name -> incr last; Ident.rename_with_stamp !last (Ident.create_local name)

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

let matches id e =
  match e.exp_desc with
  | Texp_ident {path=Pident actual;_} -> Ident.same id actual
  | _ -> false

let path names = List.fold_left (fun p name -> Path.Pdot (p,name)) stdlib names

let call fn e =
  match e.exp_desc with
  | Texp_apply ({exp_desc=Texp_ident {path=p;_};_},args,_,_,_,_) when Path.same p fn ->
      List.map (function
        | Types.Nolabel,Arg (a,_) -> a
        | _ -> fail e.exp_loc "unexpected label on %s" (Path.name p)) args
  | _ -> []

let binding flag e =
  match e.exp_desc with
  | Texp_let (kind,[{vb_pat;vb_expr;_}],body) when flag = kind ->
      binder vb_pat,vb_expr,body
  | _ -> fail e.exp_loc "expected a single binding"

let function_body e =
  match e.exp_desc with
  | Texp_function {params;body=Tfunction_body body;_} ->
      List.map (fun p -> match p.fp_kind with
        | Tparam_pat pat -> p.fp_arg_label,pat
        | _ -> fail p.fp_loc "unexpected default argument") params,body
  | _ -> fail e.exp_loc "expected a direct function"

let sequence e =
  match e.exp_desc with
  | Texp_sequence (first,_,rest) -> first,rest
  | _ -> fail e.exp_loc "expected sequencing"

let refers fn e =
  match e.exp_desc with
  | Texp_ident {path;_} -> Path.same path fn
  | _ -> false

let integer n e = match e.exp_desc with
  | Texp_constant (Const_int m) -> n = m
  | _ -> false
