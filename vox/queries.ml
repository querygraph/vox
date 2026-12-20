(* The worker can see a shared Recall.row or one such row per request.
   Check the closed shape, constructor identities and complete callback. *)
open Typedtree
open Frontend
open Protocol

let facts item =
  let decl = Finite.declaration "facts" item in
  let row t = match t.ctyp_desc with
    | Ttyp_constr (ty,_,[]) -> Path.same ty (module_path "Dune__exe" "Recall.row")
    | _ -> false in
  let timed t = match t.ctyp_desc with
    | Ttyp_constr (ty,_,[r]) -> Path.same ty Predef.path_iarray && row r
    | _ -> false in
  let argument name valid c =
    match c.cd_vars,c.cd_args,c.cd_res with
    | [],Cstr_tuple [arg],None when c.cd_name.txt = name && valid arg.ca_type -> ()
    | _ -> fail c.cd_loc "expected immutable metadata for %s" name in
  match decl.typ_kind with
  | Ttype_variant [shared;per_request] ->
      argument "Shared" row shared;
      argument "Timed" timed per_request;
      Path.Pident decl.typ_id
  | _ -> fail decl.typ_loc "expected shared and per-request facts"

let decide ty =
  let which = choice ["ownClock",var "index";"firstClock",int 0] in
  let clearance = choice ["ownCeiling",var "ceiling";
                          "forceSecret",ctor (Recall_client.verified "level") "Secret" []] in
  let select = cases (var "facts") [
    pat_ctor ty "Shared" [bind "shared"],event "shared" (var "shared");
    pat_ctor ty "Timed" [bind "rows"],event "timed" (call "Iarray.get" [var "rows";which])] in
  fn [bind "index";bind "ceiling";bind "facts"] @@
  define "row" select @@
  event "decide" (app (global (module_path "Dune__exe" "Recall.decide")) [clearance;var "row"])

let search =
  let prepare = fn [bind "i";tuple_pat [bind "limit";bind "ceiling"]] @@
    tuple [var "limit";invoke "decide" [var "i";var "ceiling"]] in
  labelled_fn [Optional "pool",bind "pool";named "jobs" (bind "jobs");named "grain" (bind "grain");
               plain (bind "view");plain (bind "requests")] @@
  define "prepare" (event "prepare" prepare) @@
  event "batch" (labelled (global (module_path "Aurox" "First.batch"))
    [Optional "pool",var "pool";named "jobs" (var "jobs");named "grain" (var "grain");
     plain (var "view");plain (call "Iarray.mapi" [var "prepare";var "requests"])])

let inspect s =
  match s.str_items with
  | [schema;_;_] ->
      let ty = facts schema in
      let id,a,f = exported s "decide" and _,b,g = exported s "search" in
      `Assoc ["decide",check a (decide ty) f;"search",check ~locals:["decide",id] b search g]
  | _ -> failwith "unexpected Queries structure"
