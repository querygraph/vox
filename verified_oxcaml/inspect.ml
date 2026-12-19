(* This is the only compiler-libs client. Keep compiler identities until
   primitive and binder resolution is complete. Never parse printed types. *)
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

let atom path ty =
  match Types.get_desc ty with
  | Tconstr (p,[],_) -> Path.same p path
  | _ -> false

let int = atom Predef.path_int

let result e =
  let ty = e.exp_type in
  if int ty then "int"
  else if atom Predef.path_bool ty then "bool"
  else if atom Predef.path_unit ty then "unit"
  else if atom Predef.path_string ty then "string"
  else match Types.get_desc ty with
    | Tunboxed_tuple [None,a;None,b] when int a && int b -> "int#int"
    | _ -> fail e.exp_loc "unsupported result type"

let stdlib = Path.Pident (Ident.create_persistent "Stdlib")
let array_limit = Path.Pdot (Path.Pdot (stdlib,"Sys"),"max_array_length")

let primitive loc path =
  let allowed = ["||";"<";">";"=";"+";"-";"*";"/";"min";"invalid_arg"] in
  match List.find_opt (fun name -> Path.same path (Path.Pdot (stdlib,name))) allowed with
  | Some name -> name
  | None -> fail loc "unsupported callee %s (expected a resolved Stdlib primitive)"
              (Path.name path)

let rec expression env e =
  if e.exp_extra <> [] then fail e.exp_loc "unsupported expression annotation";
  let node op args =
    `Assoc ["op",`String op; "type",`String (result e);
            "span",span e.exp_loc; "args",`List args] in
  let read = expression env in
  match e.exp_desc with
  | Texp_constant (Const_int i) -> node "literal" [`Int i]
  | Texp_constant (Const_string (s,_,_)) -> node "string" [`String s]
  | Texp_ident {path;_} when Path.same path array_limit ->
      node (Path.name path) []
  | Texp_ident {path=Pident id;_} ->
      (match List.find_index (Ident.same id) env with
       | Some i -> node "var" [`Int i]
       | None -> fail e.exp_loc "unbound reference %s" (Ident.name id))
  | Texp_apply ({exp_desc=Texp_ident {path;_};exp_extra=[];exp_loc;_},args,_,_,_,_) ->
      let name = primitive exp_loc path in
      let arg = function
        | Types.Nolabel,Arg (arg,_) -> read arg
        | _ -> fail e.exp_loc "expected positional arguments" in
      node ("Stdlib." ^ name) (List.map arg args)
  | Texp_ifthenelse (test,yes,no) ->
      node "if" (List.map read (test :: yes :: Option.to_list no))
  | Texp_sequence (first,_,last) -> node "seq" [read first;read last]
  | Texp_let (Nonrecursive,[binding],body) ->
      let id = binder binding.vb_pat in
      node "let" [read binding.vb_expr;expression (id :: env) body]
  | Texp_unboxed_tuple [None,a,_;None,b,_] -> node "pair" [read a;read b]
  | _ -> fail e.exp_loc "unsupported expression in scheduler fragment"

let definition structure name =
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
  | Some {exp_desc=Texp_function {params;body=Tfunction_body body;ret_sort;_};
          exp_extra=[];exp_loc;_} ->
      let param p = match p.fp_kind with
        | Tparam_pat pat when int pat.pat_type -> binder pat
        | _ -> fail p.fp_loc "expected an int parameter" in
      let env = List.map param params in
      let labels = List.map (fun p -> p.fp_arg_label) params in
      let open Types in
      let expected = if name = "chunks" then [Labelled "grain";Nolabel]
        else [Labelled "grain";Nolabel;Nolabel] in
      if labels <> expected || result body <> (if name = "chunks" then "int" else "int#int")
      then fail exp_loc "unexpected signature for %s" name;
      `Assoc ["name",`String name; "uid",`String (Format.asprintf "%a" Shape.Uid.print uid);
              "span",span exp_loc; "layout",`String (Format_doc.asprintf "%a" Jkind.Sort.format ret_sort);
              "params",`List (List.map (fun id -> `String (Ident.name id)) env);
              "body",expression env body]
  | _ -> failwith ("no direct implementation for " ^ name)

let inspect source file =
  let info = Cmt_format.read_cmt file in
  let unit_name = Compilation_unit.name_as_string info.cmt_modname in
  if unit_name <> "Leanox_core__Parallel" then failwith ("wrong unit " ^ unit_name);
  if info.cmt_sourcefile <> Some "lib/parallel.ml" ||
     info.cmt_source_digest <> Some (Digest.file source)
  then failwith "stale or mismatched source for Parallel";
  let structure = match info.cmt_annots with
    | Implementation s -> s
    | _ -> failwith "expected complete implementation" in
  let import x =
    Compilation_unit.Name.to_string (Import_info.name x),
    (match Import_info.crc x with Some s -> `String (Digest.to_hex s) | None -> `Null) in
  `Assoc ["unit",`String unit_name;
          "argv",`List (List.map (fun s -> `String s) (Array.to_list info.cmt_args));
          "imports",`Assoc (List.map import (Array.to_list info.cmt_imports));
          "intBits",`Int Sys.int_size;"arrayLimit",`Int Sys.max_array_length;
          "definitions",`List (List.map (definition structure) ["chunks";"range"])]

let () =
  try Yojson.Safe.to_channel stdout (inspect Sys.argv.(1) Sys.argv.(2))
  with Failure msg -> prerr_endline msg;exit 1
