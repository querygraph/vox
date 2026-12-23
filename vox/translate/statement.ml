(* What the kernels have to say that they proved about each function. They print every name in
   full, with all implicit arguments. This reads only the checked program and spells every law
   again, apart from [Goal], so a mistake in how a proof is stated can't hide itself. *)
open Program

let code name = Printf.sprintf "\"vox.Code.%s\"" name
let words = String.concat " "
let parens parts = "(" ^ words parts ^ ")"

let rec ty = function
  | Param i -> Text.indexed "A" i
  | Data ("bool", []) -> {|"std.Bool.Bool"|}
  | Data ("int", []) -> {|"std.Int.ℤ"|}
  | Data ("iarray", args) -> parens (code "Machine.Buffer" :: List.map ty args)
  | Data ("option", args) -> parens ({|"std.Option.Option"|} :: "{0}" :: List.map ty args)
  | Data ("list", args) -> parens ({|"std.List.Defs.List"|} :: "{0}" :: List.map ty args)
  | Data (name, args) ->
    let own = match String.index_opt name '.' with
      | Some dot -> Printf.sprintf "\"vox.Provider.Code%s\"" (String.sub name dot (String.length name - dot))
      | None -> code name in
    Text.app own (List.map ty args)
  | Arrow _ | Tuple _ | Capability _ -> failwith "unexpected checked worker type"

let arguments f = Target.low :: Target.high :: List.mapi (fun i _ -> Text.indexed "p" i) f.inputs

(* One of the rules of a function, applied to its arguments. *)
let rule functions ?(checked = false) ?(extra = []) f (r : rule) =
  let { Resolved.func = callee; given; _ } = List.assoc r.predicate functions in
  let types = match r.types with Some types -> types | None -> List.init callee.arity (fun i -> Param i) in
  let name = if checked then Model.run r.predicate else r.predicate in
  parens ((code name :: List.map ty types) @ Promise.values given @ arguments f @ extra)

(* Every array result has one of these laws. A direct one says what each position holds, without
   an outcome for a worker that raises. *)
type law = { direct : bool; dynamic : bool; filled : bool; sliced : bool }

let law_of f =
  match traversal f with
  | Some { operation = Fill { ranges = Some s; _ }; _ } -> { direct = true; dynamic = supplied s <> []; filled = true; sliced = true }
  | Some { operation = Fill _; _ } -> { direct = true; dynamic = false; filled = true; sliced = false }
  | Some { operation = Parallel s; _ } -> { direct = false; dynamic = supplied s <> []; filled = false; sliced = false }
  | _ -> { direct = true; dynamic = false; filled = false; sliced = false }

let law_name = function
  | { sliced = true; dynamic; _ } -> if dynamic then "Parallel.AllSlices" else "Parallel.Slices"
  | { filled = true; _ } -> "Fill.Verified"
  | { direct = true; _ } -> "Direct.Verified"
  | { dynamic; _ } -> if dynamic then "Parallel.AllSettings" else "Parallel.Verified"

let same_name = function
  | { sliced = true; dynamic; _ } -> if dynamic then "Reference.AllSlices" else "Reference.Slices"
  | { direct = true; filled; _ } -> if filled then "Reference.Filled" else "Reference.Equivalent"
  | { dynamic; _ } -> if dynamic then "Reference.AllSettings" else "Reference.Verified"

let expected ~records functions (d : Resolved.definition) =
  let f = d.func in
  let rule = rule functions in
  let element = Fragment.element f.output in
  let own = Option.map (rule f) in
  let program = parens ((code f.name :: Spelling.parameters f.arity) @ Promise.values d.given @ arguments f) in
  let safe f =
    if f.check <> None then {|(λ b. "std.Path.◌≡◌" {0} "std.Bool.Bool" b "std.Bool.true")|}
    else match Goal.validity records (Fragment.element f.output) with
      | Some condition -> parens [ code condition; Target.low; Target.high ]
      | None -> {|(λ x. "Prim.Unit" {0})|} in
  let returns f clause = words [ code "Contract.returns"; ty (Fragment.element f.output); safe f; clause ] in
  let each f = Option.map (rule ~extra:[ Target.position ] f) (Program.rule Ensures_each f) in
  (* What holds for a result, or for the one at each position. *)
  let promise =
    match each f, own (Program.rule Ensures f) with
    | Some clause, _ | None, Some clause -> "(" ^ returns f clause ^ ")"
    | None, None -> safe f in
  let cell f =
    match each f with
    | Some clause -> Printf.sprintf "(λ %s. %s)" Target.position (returns f clause)
    | None -> parens [ code "Direct.each"; ty (Fragment.element f.output); safe f ] in
  let law =
    match d.body with
    | Compute _ -> [ String.sub program 1 (String.length program - 2); promise ]
    | Entry { worker; _ } ->
      [ code (Entry.names worker.func).theorem; ty (Fragment.element worker.func.output); program; cell worker.func ]
    | Each _ | Map _ ->
      let law = law_of f in
      let bounds = if law.filled then [ Target.low; Target.high ] else [] in
      (match own (Program.rule Same_as f) with
       | Some other -> [ code (same_name law); ty element; program; other ] @ bounds @ [ promise ]
       | None ->
         let result =
           match d.body with
           | _ when law.direct -> cell f
           | Map { mapped = { func; types; imported }; _ } when f.check = None ->
             let source = Fragment.element (List.hd f.inputs) in
             let name = if imported then Printf.sprintf "\"vox.Provider.Code.%s\"" func.name else code func.name in
             parens [ code "Parallel.maps"; ty source; ty element; Text.app name (List.map ty types); Text.indexed "p" 0 ]
           | _ when each f <> None ->
             Printf.sprintf "(λ %s. %s)" Target.position
               (words [ code "Parallel.ensures"; ty element; promise; {|"Prim.⊥"|} ])
           | _ ->
             let raises = Resolved.fails d.body && f.check = None in
             parens [ code "Parallel.result"; ty element; promise; (if raises then {|("Prim.Unit" {0})|} else {|"Prim.⊥"|}) ] in
         [ code (law_name law); ty element; program ] @ bounds @ [ result ])
    | Fold _ ->
      let counter = match traversal f with Some { operation = Fold { counter; _ }; _ } -> counter | _ -> false in
      let invariant =
        match Program.rule Invariant f with Some r -> rule ~checked:true f r | None -> code "Fold.unrestricted" in
      let step = own (Program.rule Step f) in
      let name =
        if step <> None then "Iteration.WithSteps" else if counter then "Iteration.Verified" else "Fold.Verified" in
      [ code name; Target.low; Target.high; program; invariant; promise ] @ Option.to_list step
    | Search { search; _ } ->
      let library = Search.library search in
      let item = match f.output with Data ("option", [ t ]) when search = First_item -> [ ty t ] | _ -> [] in
      match Program.rule (Search.criterion search) f with
      | Some r -> (code (library ^ ".Verified") :: item) @ [ program; rule ~checked:true f r ]
      | None -> (code (library ^ ".Correct") :: item) @ [ program ] in
  match Program.rule Requires f with
  | None -> words law
  | Some r -> words [ code (if r.universal then "Guard.given" else "Contract.given"); rule f r; parens law ]
