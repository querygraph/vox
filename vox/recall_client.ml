(* A closed client over the generated tables. Resolve both the record
   projections and the path of the policy module before checking the
   order of calls. Accept no wildcard, guard or exception branch. *)
open Typedtree
open Frontend
open Protocol

let verified name = module_path "Dune__exe" ("Verified." ^ name)

let row item =
  let d = Finite.declaration "row" item in
  let fields = match d.typ_kind with
    | Ttype_record labels -> labels
    | _ -> fail d.typ_loc "expected an immutable row record" in
  let schema = ["id",Predef.path_string; "level",verified "level";
                "inside",Predef.path_bool; "unrestricted",Predef.path_bool;
                "valid",Predef.path_bool; "expired",Predef.path_bool;
                "allowed",Predef.path_bool] in
  parts d.typ_loc schema fields;
  let ids = List.map2 (fun (name,ty) l ->
    match l.ld_mutable,l.ld_type.ctyp_desc with
    | Types.Immutable,Ttyp_poly ([],{ctyp_desc=Ttyp_constr (p,_,[]);_})
      when l.ld_name.txt = name && Path.same p ty ->
        name,l.ld_uid
    | _ -> fail l.ld_loc "expected immutable row.%s" name) schema fields in
  fun name ctx e -> match e.exp_desc with
    | Texp_field {record;label;_}
      when Path.same (Data_types.lbl_res_type_path label) (Pident d.typ_id)
        && Shape.Uid.equal label.lbl_uid (List.assoc name ids) ->
        var "row" ctx record
    | _ -> fail e.exp_loc "expected row.%s" name

let rec alternatives : type k. Path.t -> k general_pattern -> string list =
  fun ty p -> match p.pat_desc with
    | Tpat_value x -> alternatives ty (x :> pattern)
    | Tpat_or (a,b,None) -> alternatives ty a @ alternatives ty b
    | Tpat_construct (_,c,_,[],None) when Path.same (Data_types.cstr_res_type_path c) ty ->
        [c.cstr_name]
    | _ -> fail p.pat_loc "expected a constant of %s" (Path.name ty)

let outcomes kind subject rules ctx e =
  let ty = verified kind in
  match e.exp_desc with
  | Texp_match (arg,_,cs,[],Total) ->
      subject ctx arg;
      parts e.exp_loc rules cs;
      List.iter2 (fun (expected,body) c ->
        if c.c_guard <> None || c.c_cont <> None ||
           alternatives ty c.c_lhs <> expected then
          fail c.c_lhs.pat_loc "unexpected %s branch" kind;
        body ctx c.c_rhs) rules cs
  | _ -> fail e.exp_loc "expected exhaustive match on %s" kind

let decide field =
  let gate = event "policyVerdict" (app (global (verified "verdict"))
    (List.map field ["inside";"unrestricted";"valid";"expired";"allowed"])) in
  let clearance = event "policyLabels" (app (global (verified "labels"))
    [field "level";var "ceiling"]) in
  let disclose = event "searchOnly" (app (global (verified "disclosure"))
    [var "within";bool false]) in
  let eligible =
    binds [tuple_pat [bind "within";any],clearance] @@
    outcomes "disclosure" disclose [
      ["Reveal"],event "revealId" (some (field "id"));
      ["Suppress";"Redact"],event "hideId" none] in
  fn [bind "ceiling";bind "row"] @@
  outcomes "verdict" gate [
    ["Outside";"Quarantined";"Invalid";"Expired";"Denied"],event "rejectRow" none;
    ["Visible"],eligible]

let search =
  labelled_fn [Optional "pool",bind "pool";named "jobs" (bind "jobs");
               named "grain" (bind "grain");named "limit" (bind "limit");
               named "ceiling" (bind "ceiling");plain (bind "rows")] @@
  event "rankedSearch" (labelled (global (module_path "Aurox" "Ordered.filter_map"))
    [Optional "pool",var "pool";named "jobs" (var "jobs");named "grain" (var "grain");
     named "limit" (var "limit");plain (invoke "decide" [var "ceiling"]);plain (var "rows")])

let inspect s =
  match s.str_items with
  | [record;_;_] ->
      let field = row record in
      let id,u,f = exported s "decide" and _,v,g = exported s "search" in
      `Assoc ["decision",check u (decide field) f;
              "search",check ~locals:["decide",id] v search g]
  | _ -> failwith "unexpected recall client structure"
