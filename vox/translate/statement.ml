(* What the kernels have to say that they proved about each function. They print every name in
   full, with all implicit arguments. This reads only the checked program and spells every law
   again, apart from [Goal], so a mistake in how a proof is stated can't hide itself. *)
open Program

let code name = Printf.sprintf "\"vox.Code.%s\"" name
let words = String.concat " "
let parens parts = "(" ^ words parts ^ ")"

(* The parentheses that go around a type only if it is an argument. *)
let bare ty = if ty.[0] = '(' then String.sub ty 1 (String.length ty - 2) else ty

let rec ty ?(namespace = "Code") t =
  let ty = ty ~namespace in
  match t with
  | Param i -> Text.indexed "A" i
  | Data ("bool", []) -> {|"std.Bool.Bool"|}
  | Data (("int" | "char"), []) -> {|"std.Int.ℤ"|}
  | t when t = string -> parens [ code "Machine.Buffer"; ty int ]
  | Data ("iarray", args) -> parens (code "Machine.Buffer" :: List.map ty args)
  | Data ("option", args) -> parens ({|"std.Option.Option"|} :: "{0}" :: List.map ty args)
  | Data ("list", args) -> parens ({|"std.List.Defs.List"|} :: "{0}" :: List.map ty args)
  | Data (name, args) ->
    let own = match String.index_opt name '.' with
      | Some dot -> Printf.sprintf "\"vox.Provider.Code%s\"" (String.sub name dot (String.length name - dot))
      | None -> Printf.sprintf "\"vox.%s.%s\"" namespace name in
    Text.app own (List.map ty args)
  (* An application binds tighter than both, and a product tighter than an arrow. The printer
     still puts parentheses around a product before an arrow. *)
  | Arrow parts ->
    let last = List.length parts - 1 in
    let part i t = match t with Data _ -> bare (ty t) | Tuple _ when i = last -> bare (ty t) | _ -> ty t in
    Text.parens " → " (List.mapi part parts)
  | Tuple parts ->
    let part t = match t with Data _ -> bare (ty t) | _ -> ty t in
    Text.parens " × " (List.map part parts)
  | Capability _ -> failwith "unexpected checked worker type"

(* What a theorem assumes. A function's theorem may only ask for what every call provides. *)

let binder name ty = Printf.sprintf "(%s : %s)" name (bare ty)

let type_parameters f = List.map (fun name -> binder name "Type 0") (Spelling.parameters f.arity)

(* Plain data: any inputs of the right types. *)
let inputs ~namespace f =
  type_parameters f @ List.mapi (fun i t -> binder (Text.indexed "p" i) (ty ~namespace t)) f.inputs

(* The functions of the libraries, and then the rules that they keep. *)
let promises context =
  let name (p : Promise.t) kind =
    Printf.sprintf "\"vox.Interface.%s.%s₀%s\"" (Promise.interface p.unit_name) kind p.promised in
  let rule (p : Promise.t) = words ((name p "Rule" :: Promise.values p.needs) @ [ Promise.value p ]) in
  List.map (fun p -> binder (Promise.value p) (name p "Shape")) context @ List.map rule context

let zero = {|("std.Int.pos" "std.Nat.zero")|}
let next = {|"std.Int.suc_ℤ"|}
let previous = {|"std.Int.pred_ℤ"|}
let at_most a b = words [ code "Machine.Le"; a; b ]

(* Machine integers and arrays: every integer is in its range, wherever it is. *)
let premises ~records (d : Resolved.definition) =
  let f = d.func in
  let records = match d.body with Map _ -> [] | _ -> records in
  let integer = ty int in
  let holds condition x = words [ code condition; Target.low; Target.high; x ] in
  let rec ranges t x =
    match t, Records.record records t with
    | t, _ when t = int -> [ at_most Target.low x; at_most x Target.high ]
    | t, _ when t = char -> [ at_most zero x; at_most x (code "Digits.n255") ]
    | Data ("option", _), _ -> List.map (fun c -> holds c x) (Option.to_list (Goal.validity records t))
    | t, _ when Fragment.array t ->
      let element = Fragment.element t in
      let cells condition =
        Printf.sprintf {|((j : %s) → (w : %s %s.0 j) → %s)|} integer (code "Machine.Index") x
          (holds condition (Printf.sprintf "(%s.1 j w)" x)) in
      at_most zero (x ^ ".0") :: at_most (x ^ ".0") (if Fragment.limited t then Target.cap else Target.high)
      :: List.map cells (Option.to_list (Goal.validity records element))
    | _, Some record ->
      List.concat (List.mapi (fun i t -> ranges t (parens [ code (Records.projection record i); x ])) (Records.fields record))
    | _, None -> [] in
  let input i t = let x = Text.indexed "p" i in binder x (ty t) :: ranges t x in
  let capacity =
    if List.exists Fragment.limited f.inputs then
      [ binder Target.cap integer; at_most zero Target.cap; at_most Target.cap Target.high ]
    else [] in
  type_parameters f @ promises d.context
  @ [ binder Target.low integer; binder Target.high integer;
      at_most Target.low (parens [ previous; zero ]); at_most (parens [ next; zero ]) Target.high ]
  @ capacity @ List.concat (List.mapi input f.inputs)

(* A proof can also use the numbers of the machine that the program was compiled for. *)
let known (target : Target.t) premise =
  let limits = List.map (fun (name, _) -> name, Target.value target name) Digits.limits in
  let is (name, number) =
    premise = words [ {|"std.Path.◌≡◌" {0}|}; ty int; name; code ("Digits." ^ number) ] in
  let rec value text =
    let inside step = Text.inside ("(" ^ step ^ " ") ")" text in
    match inside next, inside previous with
    | Some text, _ -> Option.map Z.succ (value text)
    | _, Some text -> Option.map Z.pred (value text)
    | None, None -> if text = zero then Some Z.zero else List.assoc_opt text limits in
  let in_order text =
    (* Try each space, since a term contains some. *)
    let split i =
      if text.[i] <> ' ' then false
      else match value (String.sub text 0 i), value (Str.string_after text (i + 1)) with
        | Some a, Some b -> Z.leq a b
        | _ -> false in
    List.exists split (List.init (String.length text) Fun.id) in
  List.exists is Digits.limits
  || Option.fold ~none:false ~some:in_order (Text.inside (code "Machine.Le" ^ " ") "" premise)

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
  let fits f =
    match Goal.validity records (Fragment.element f.output) with
    | Some condition -> parens [ code condition; Target.low; Target.high ]
    | None -> {|(λ x. "Prim.Unit" {0})|} in
  let safe f =
    if f.check <> None then {|(λ b. "std.Path.◌≡◌" {0} "std.Bool.Bool" b "std.Bool.true")|} else fits f in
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
        match Program.rule Invariant f with Some r -> rule ~checked:true f r | None -> parens [ code "Fold.unrestricted"; ty f.output ] in
      let step = own (Program.rule Step f) in
      let name, range =
        if step <> None then "Iteration.WithSteps", [ Target.low; Target.high ]
        else if counter then "Iteration.Verified", [ Target.low; Target.high ]
        else "Fold.Verified", [] in
      (code name :: ty f.output :: range) @ [ fits f; program; invariant; promise ] @ Option.to_list step
    | Search { search; _ } ->
      let library = Search.library search in
      let item = match f.output with Data ("option", [ t ]) when search = First_item -> [ ty t ] | _ -> [] in
      match Program.rule (Search.criterion search) f with
      | Some r -> (code (library ^ ".Verified") :: item) @ [ program; rule ~checked:true f r ]
      | None -> (code (library ^ ".Correct") :: item) @ [ program ] in
  match Program.rule Requires f with
  | None -> words law
  | Some r -> words [ code (if r.universal then "Guard.given" else "Contract.given"); rule f r; parens law ]
