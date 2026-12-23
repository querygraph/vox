(* Read the payload action on each branch, preserving the exact input
   to the query, the policy and the projection, and the callback binding. *)
open Typedtree
open Frontend
open Protocol

let absent = pat_ctor Predef.path_option "None" []
let present p = pat_ctor Predef.path_option "Some" [p]
let action = choice ["skipPayload",none;"readPayload",some (invoke "reveal" [var "row"])]
let params bind =
  List.map (fun name -> named name (bind name)) ["ceiling";"project";"reveal"]

let choose =
  labelled_fn (params bind @ [plain (bind "row")]) @@
  cases (event "matchRow" (invoke "project" [var "row"])) [
    absent,action;
    present (bind "facts"),
    cases (event "checkPolicy" (app (global (module_path "Dune__exe" "Recall.decide"))
        [var "ceiling";var "facts"])) [
      absent,action; present any,action]]

let search =
  labelled_fn (named "limit" (bind "limit") :: params bind @ [plain (bind "rows")]) @@
  event "selectRanked" (labelled (global (module_path "Aurox" "First.select"))
    [named "limit" (var "limit");plain (labelled (var "choose") (params var));plain (var "rows")])

let inspect s =
  match s.str_items with
  | [_;_] ->
      let id,u,f = exported s "choose" and _,v,g = exported s "search" in
      `Assoc ["choose",check u choose f;"search",check ~locals:["choose",id] v search g]
  | _ -> failwith "unexpected Ranked structure"
