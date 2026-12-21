(* Keep compiler identities until primitive and binder resolution is complete. *)
open Typedtree
open Frontend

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
  let _,uid,impl = exported structure name in
  match impl with
  | {exp_desc=Texp_function {params;body=Tfunction_body body;ret_sort;_};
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

let annotation unit_name path source file =
  let info = Cmt_format.read_cmt file in
  let actual = Compilation_unit.name_as_string info.cmt_modname in
  if actual <> unit_name then failwith ("wrong unit " ^ actual);
  if info.cmt_sourcefile <> Some path ||
     info.cmt_source_digest <> Some (Digest.file source)
  then failwith ("stale or mismatched source for " ^ unit_name);
  info

let interface unit_name path check source file =
  let info = annotation unit_name path source file in
  match info.cmt_annots,info.cmt_interface_digest with
  | Interface s,Some crc ->
      check s;
      `String (Digest.to_hex crc)
  | _ -> failwith ("expected complete interface for " ^ unit_name)

let report unit_name (info : Cmt_format.cmt_infos) fields =
  let import x =
    Compilation_unit.Name.to_string (Import_info.name x),
    (match Import_info.crc x with Some s -> `String (Digest.to_hex s) | None -> `Null) in
  `Assoc (["unit",`String unit_name;
           "argv",`List (List.map (fun s -> `String s) (Array.to_list info.cmt_args));
           "imports",`Assoc (List.map import (Array.to_list info.cmt_imports));
           "intBits",`Int Sys.int_size;"arrayLimit",`Int Sys.max_array_length] @ fields)

let read_signature ?provider ~temporary source file =
  let path = Filename.basename source in
  let unit_name = String.capitalize_ascii (Filename.chop_suffix path ".mli") in
  let info = annotation unit_name path source file in
  match info.cmt_annots,info.cmt_interface_digest with
  | Interface s,Some crc ->
      let items = Pure_signature.checked source s in
      let finish keep =
        report unit_name info ["digest",`String (Digest.to_hex crc);
                               "declarations",Pure_signature.inspect ?provider ~temporary ~keep items] in
      items,finish
  | _ -> failwith ("expected complete interface for " ^ unit_name)

let module_interface ?provider source file =
  let _,finish = read_signature ?provider ~temporary:false source file in
  finish (fun _ -> true)

let inspect ?provider ?signature ?request kind source file =
  let unit_name,path = match kind with
    | "parallel" | "worker" | "pool" | "scheduler-body" -> "Leanox_core__Parallel","lib/parallel.ml"
    | "stream" -> "Leanox_core__Record_stream","lib/record_stream.ml"
    | "aurox" -> "Aurox__Parallel","aurox/parallel.ml"
    | "scheduler" -> "Aurox__Scheduler","aurox/scheduler.ml"
    | "histogram" -> "Aurox__Histogram","aurox/histogram.ml"
    | "snapshot" -> "Aurox__Snapshot","aurox/snapshot.ml"
    | "first" -> "Aurox__First","aurox/first.ml"
    | "ordered" -> "Aurox__Ordered","aurox/ordered.ml"
    | "decisions" -> "Dune__exe__Verified","examples/typesec/verified.ml"
    | "module" ->
        let path = Filename.basename source in
        String.capitalize_ascii (Filename.chop_suffix path ".ml"),path
    | "decision" -> "Decision","decision.ml"
    | "queries" -> "Dune__exe__Queries","examples/typesec/queries.ml"
    | "ranked" -> "Dune__exe__Ranked","examples/typesec/ranked.ml"
    | "recall" -> "Dune__exe__Recall","examples/typesec/recall.ml"
    | "client" -> "Dune__exe__Probe","vox/probe.ml"
    | _ -> failwith ("unknown contract " ^ kind) in
  let info = annotation unit_name path source file in
  let structure = match info.cmt_annots with
    | Implementation s -> s
    | _ -> failwith "expected complete implementation" in
  let fields = match kind with
    | "parallel" | "worker" | "aurox" | "scheduler-body" ->
        let definitions = List.map (definition structure) ["chunks";"range"] in
        let worker = if kind = "parallel" then `Null else Worker.inspect structure in
        (if kind = "aurox" || kind = "scheduler-body" then ["pool",Pool.inspect structure] else []) @
        ["worker",worker;"definitions",`List definitions]
    | "pool" -> ["pool",Pool.inspect structure]
    | "stream" -> ["stream",Stream.inspect structure]
    | "scheduler" -> ["scheduler",Aurox.scheduler structure]
    | "histogram" -> Aurox.histogram structure
    | "snapshot" -> ["snapshot",Snapshot.inspect structure]
    | "first" -> First.inspect structure
    | "ordered" -> ["selection",Selection.inspect structure]
    | "decisions" -> ["tables",Finite.inspect structure]
    | "module" ->
        (* Read a pair together. Include the functions requested in
           the signature before lowering either side to declarations. *)
        let items,interface = match signature with
          | None -> [],(fun _ -> [])
          | Some (src,cmti) ->
              let items,finish = read_signature ?provider ~temporary:(Option.is_some request) src cmti in
              items,(fun keep -> ["signature",finish keep]) in
        let definitions,keep = Pure.inspect ?provider ~request ~interface:items source structure in
        definitions @ interface keep
    | "decision" -> ["decision",Finite.decision structure]
    | "ranked" -> ["ranked",Ranked.inspect structure]
    | "queries" -> ["queries",Queries.inspect structure]
    | "recall" -> ["recall",Recall_client.inspect structure]
    | "client" -> ["caller",Client.inspect structure]
    | _ -> assert false in
  report unit_name info fields

let interface_id file =
  let info = Cmi_format.read_cmi_lazy file in
  let self = Array.find_opt (fun x -> Compilation_unit.Name.equal (Import_info.name x) info.cmi_name)
      info.cmi_crcs in
  match Option.bind self Import_info.crc with
  | Some crc -> `List [`String (Compilation_unit.Name.to_string info.cmi_name);
                       `String (Digest.to_hex crc)]
  | None -> failwith ("no self digest in " ^ file)

let () =
  try match Array.to_list Sys.argv with
    | [_;"arguments";file] ->
        let args = (Cmt_format.read_cmt file).cmt_args in
        Reader_json.to_channel stdout (`Assoc [
          "argv",`List (List.map (fun arg -> `String arg) (Array.to_list args))])
    | _ :: "interfaces" :: files ->
        Reader_json.to_channel stdout (`List (List.map interface_id files))
    | [_;("parallel-op" | "range-op" as op);src;cmt] ->
        let unit_name,path,uid = if op = "parallel-op" then
            "Aurox__Parallel","aurox/parallel.mli",Parallel_call.signature Signatures.parallel "init"
          else "Aurox__Scheduler","aurox/scheduler.mli",Parallel_call.signature Signatures.scheduler "map" in
        let info = annotation unit_name path src cmt in
        begin match info.cmt_annots,info.cmt_interface_digest with
        | Interface s,Some crc ->
            Reader_json.to_channel stdout
              (`Assoc ["uid",`String (uid s);"digest",`String (Digest.to_hex crc)])
        | _ -> failwith "expected a complete Aurox signature"
        end
    | [_;"module-interface";src;cmti;provider] ->
        Reader_json.to_channel stdout (module_interface ~provider src cmti)
    | [_;"module-interface";src;cmti] -> Reader_json.to_channel stdout (module_interface src cmti)
    | [_;"signature";src;cmt] -> Reader_json.to_channel stdout
        (interface "Aurox__Scheduler" "aurox/scheduler.mli" Signatures.scheduler src cmt)
    | [_;"snapshot-interface";src;cmt] -> Reader_json.to_channel stdout
        (interface "Aurox__Snapshot" "aurox/snapshot.mli" Signatures.snapshot src cmt)
    | [_;"parallel-interface";src;cmt] -> Reader_json.to_channel stdout
        (interface "Aurox__Parallel" "aurox/parallel.mli" Signatures.parallel src cmt)
    | _ :: "module" :: src :: cmt :: options ->
        let request,options = match options with
          | "--only" :: name :: rest -> Some name,rest
          | rest -> None,rest in
        let signature,imports = match options with
          | "--interface" :: mli :: cmti :: rest -> Some (mli,cmti),rest
          | rest -> None,rest in
        let provider = match imports with
          | [] -> None | [name] -> Some name | _ -> failwith "expected at most one provider" in
        Reader_json.to_channel stdout
          (inspect ?provider ?signature ?request "module" src cmt)
    | [_;kind;src;cmt] -> Reader_json.to_channel stdout (inspect kind src cmt)
    | _ -> failwith "expected contract, source and annotation"
  with Failure msg -> prerr_endline msg;exit 1
