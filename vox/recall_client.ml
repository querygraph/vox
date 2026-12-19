(* The client grammar fixes the calls, binders and possible actions.
   Keep the actual arguments and pattern alternatives for AnTT. A swap
   can change the reason for a refusal even when no IDs change. *)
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
  fun ctx e -> match e.exp_desc with
    | Texp_field {record;label;_}
      when Path.same (Data_types.lbl_res_type_path label) (Pident d.typ_id) ->
        var "row" ctx record;
        begin match List.find_opt (fun (_,uid) -> Shape.Uid.equal uid label.lbl_uid) ids with
        | Some (name,_) -> name
        | None -> fail e.exp_loc "unrecognized row projection"
        end
    | _ -> fail e.exp_loc "expected a projection of the input row"

let located loc value = `Assoc ["value",`String value;"span",span loc]

let rec alternatives : type k. Path.t -> k general_pattern -> _ list =
  fun ty p -> match p.pat_desc with
    | Tpat_value x -> alternatives ty (x :> pattern)
    | Tpat_or (a,b,None) -> alternatives ty a @ alternatives ty b
    | Tpat_construct (_,c,_,[],None) when Path.same (Data_types.cstr_res_type_path c) ty ->
        [located p.pat_loc c.cstr_name]
    | _ -> fail p.pat_loc "expected a constant of %s" (Path.name ty)

let outcomes kind subject rules cases ctx e =
  let ty = verified kind in
  match e.exp_desc with
  | Texp_match (arg,_,cs,[],Total) ->
      subject ctx arg;
      parts e.exp_loc rules cs;
      cases := List.map2 (fun (action,body) c ->
        if c.c_guard <> None || c.c_cont <> None then
          fail c.c_lhs.pat_loc "unexpected %s branch" kind;
        let patterns = alternatives ty c.c_lhs in
        body ctx c.c_rhs;
        `Assoc ["patterns",`List patterns;"action",located c.c_rhs.exp_loc action]) rules cs
  | _ -> fail e.exp_loc "expected exhaustive match on %s" kind

let decide uid field expr =
  let facts = ref [] and levels = ref [] and modes = ref [] in
  let gates = ref [] and replies = ref [] in
  let collect entries read ctx e =
    entries := located e.exp_loc (read ctx e) :: !entries in
  let only name ctx e =
    if field ctx e <> name then fail e.exp_loc "expected row.%s" name in
  let level ctx e = match e.exp_desc with
    | Texp_field _ -> only "level" ctx e; "level"
    | _ -> var "ceiling" ctx e; "ceiling" in
  let reporting _ e = match e.exp_desc with
    | Texp_construct (_,d,_,[],_) when Path.same (Data_types.cstr_res_type_path d) Predef.path_bool ->
        d.cstr_name
    | _ -> fail e.exp_loc "expected literal reporting mode" in
  let gate = event "policyVerdict" (app (global (verified "verdict"))
    (List.init 5 (fun _ -> collect facts field))) in
  let clearance = event "policyLabels" (app (global (verified "labels"))
    [collect levels level; collect levels level]) in
  let disclose = event "searchOnly" (app (global (verified "disclosure"))
    [var "within";collect modes reporting]) in
  let eligible =
    binds [tuple_pat [bind "within";any],clearance] @@
    outcomes "disclosure" disclose [
      "giveId",event "revealId" (some (only "id"));
      "omitId",event "hideId" none] replies in
  let rule = fn [bind "ceiling";bind "row"] @@
    outcomes "verdict" gate [
      "stopHere",event "rejectRow" none;
      "checkAccess",eligible] gates in
  let decision = check uid rule expr in
  let operands = `Assoc ["facts",`List (List.rev !facts);
                         "levels",`List (List.rev !levels);
                         "report",`List (List.rev !modes);
                         "gates",`List !gates;"replies",`List !replies] in
  decision,operands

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
      let decision,operands = decide u field f in
      `Assoc ["decision",decision;"operands",operands;
              "search",check ~locals:["decide",id] v search g]
  | _ -> failwith "unexpected recall client structure"
