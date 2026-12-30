(* The generated AnTT program for a function on machine integers. Every operation names the
   conditions that make it safe, so a proof about the program covers them all. *)
open Program

let low = Target.low
let high = Target.high

let local = function Some slot -> Text.indexed "x" slot | None -> "_"
let claim f =
  (if f.entry then "entry_" else if f.rules <> [] then "contract_" else if f.check <> None then "check_" else "safe_") ^ f.name

(* Name the operand and each sum once, and say that the last one is the product. *)
let multiply ~impl ~factor ~swapped operand =
  let names = ref [ Text.indexed "m" 0, operand ] in
  let sum op a b =
    let name = Text.indexed "m" (List.length !names) in
    names := (name, Printf.sprintf "(%s.checked %s %s (Machine.%s %s %s))" impl low high op a b) :: !names;
    name in
  let x = Text.indexed "m" 0 in
  let z = Resolved.scale ~zero:Term.origin ~plus:(sum "plus") ~minus:(sum "minus") factor x in
  let y = Term.show (Digits.literal factor) in
  let a, b = if swapped then y, x else x, y in
  let answer = Printf.sprintf "(%s.expect (Product.Exact %s %s %s) %s)" impl a b z z in
  List.fold_left (fun rest (name, value) -> Printf.sprintf "(%s.bind %s (λ %s. %s))" impl value name rest) answer !names

let built ty tag parts =
  match ty with
  | Data (_, (_ :: _ as types)) -> Text.app (Eliminators.make tag) (List.map Spelling.ty types @ parts)
  | Tuple _ -> Text.product parts
  | _ -> Eliminators.construct tag parts

(* A loop needs more than that its body is safe: it runs the body, so each result comes with
   the reason why it is the only one. Then the helper functions are written that way too. *)
let run name = "run₀_" ^ name

(* A recursive function takes the number of steps that it has left, so AnTT can see that it ends. *)
let steps name = "steps₀_" ^ name
let left = "n₀"

(* Enough steps for any measure: more than an integer can count, and the depth of each argument. *)
let depth layouts ty text =
  match Layouts.find layouts ty with
  | Some (d, _) when Layouts.recursive layouts ty -> Some (Text.app (Eliminators.depth d) [ text ])
  | _ -> None

let total layouts inputs =
  let add n (ty, x) = match depth layouts ty x with Some d -> Printf.sprintf "(Recursion.both %s %s)" d n | None -> n in
  List.fold_left add (Printf.sprintf "(Recursion.plenty %s %s)" low high) inputs

(* The precondition of a call within a group, for arguments with these names. *)
let guarding ({ func; given; _ } : Resolved.definition) args names =
  let types = List.map Spelling.ty (Instance.test func (List.map Resolved.ty args)) in
  Text.app (Spelling.instance (run func.name) types) (Promise.values given @ (low :: high :: names))

let rec expression ?(position = "") ?(again = fun name -> name) ?(built_again = []) ~checked (e : Resolved.expr) =
  let impl = if checked then "Checked" else "Machine" in
  let gate = if checked then "Checked" else "Contract" in
  let expression = expression ~position ~again ~built_again ~checked in
  let named slot = Option.value (List.assoc_opt slot built_again) ~default:(local (Some slot)) in
  let value text = Printf.sprintf "(%s.value %s)" impl text in
  let bind a name body = Printf.sprintf "(%s.bind %s (λ %s. %s))" impl (expression a) name body in
  let apply name args = Text.app (impl ^ "." ^ name) (List.map expression args) in
  let bounded name args = Text.app (impl ^ "." ^ name) (low :: high :: List.map expression args) in
  match e.node with
  | Integer n -> value (Term.show (Digits.literal n))
  | Text s -> value (Characters.spelled s)
  | Boolean b -> value (string_of_bool b)
  | Var slot -> value (named slot)
  | Limit step -> value (if step = Down then low else high)
  | Step { step; wraps; operand } ->
    bounded (match wraps, step with
      | false, Up -> "inc" | false, Down -> "dec" | true, Up -> "wrapInc" | true, Down -> "wrapDec") [ operand ]
  | Arithmetic { op; wraps; left; right } ->
    bounded (match wraps, op with
      | false, Plus -> "add" | false, Minus -> "sub" | true, Plus -> "wrapAdd" | true, Minus -> "wrapSub")
      [ left; right ]
  | Scale { factor; swapped; operand } -> multiply ~impl ~factor ~swapped (expression operand)
  | Multiply (a, b) ->
    Text.app (if checked then "Times.run" else "Times.multiply") [ low; high; expression a; expression b ]
  | Divide { part; left; right } ->
    let operation = match part, checked with
      | Quotient, true -> "run" | Quotient, false -> "divide" | Remainder, true -> "runRest" | Remainder, false -> "remainder" in
    Text.app ("Quotient." ^ operation) [ expression left; expression right ]
  | Compare (op, a, b) -> apply (match op with Less -> "less" | At_most -> "atMost" | Equal -> "equal") [ a; b ]
  | Choose (a, b, c) -> apply "choose" [ a; b; c ]
  | Length a -> apply "size" [ a ]
  | Join (size, a, b) ->
    let names = [ "u₀"; "v₀"; "w₀" ] in
    List.fold_right2 bind [ size; a; b ] names (value (Text.app "Pieces.join" names))
  | Slice (s, from, size) ->
    let names = [ "u₀"; "v₀"; "w₀" ] in
    List.fold_right2 bind [ s; from; size ] names (value (Text.app "Pieces.slice" names))
  | Depth a -> bind a "u₀" (value (Text.app "pos₀" [ Option.get (depth [] (Resolved.ty a) "u₀") ]))
  | Read (a, i) when Fragment.option e.source.ty ->
    let view =
      if checked then "(Choice.observe u₀, λ _ _. (u₀, λ p. (Choice.get u₀ p, Choice.put u₀ p)))"
      else "(Choice.observe u₀)" in
    Printf.sprintf "(%s.bind %s (λ u₀. %s))" impl (apply "read" [ a; i ]) view
  | Read (a, i) -> apply "read" [ a; i ]
  | Make ("None", []) ->
    let payload = match e.source.ty with Data (_, [ t ]) -> t | t -> t in
    value (Text.app "Choice.absent" [ Spelling.ty payload ])
  | Make (tag, []) when tag <> "" -> value (built e.source.ty tag [])
  | Make ("Some", [ a ]) when Fragment.option e.source.ty -> bind a "u₀" (impl ^ ".value (some₀ u₀)")
  | Make (tag, parts) ->
    let names = List.mapi (fun i _ -> Text.indexed "part" i) parts in
    List.fold_right2 bind parts names (value (built e.source.ty tag names))
  | Apply (f, args) ->
    let names = List.mapi (fun i _ -> Text.indexed "part" i) args in
    let head = match f.node with Var slot -> named slot | _ -> invalid_arg "expected a variable for a function" in
    List.fold_right2 bind args names (value (Text.app head names))
  | Otherwise label -> Text.indexed "otherwise" label
  | Switch { subject; arms } ->
    let arm (_, slots, body) =
      if slots = [] then expression body
      else Printf.sprintf "(λ %s. %s)" (String.concat " " (List.map local slots)) (expression body) in
    bind subject "u₀" (String.concat " " (Eliminators.branch ~checked (Resolved.ty subject) :: "u₀" :: List.map arm arms))
  | Share { label; default; body } ->
    Printf.sprintf "(Choice.share %s (λ %s. %s))" (expression default) (Text.indexed "otherwise" label) (expression body)
  | Bind (slot, a, body)
    when Fragment.exists_type (function Tuple _ -> true | _ -> false) (Resolved.ty a)
         && Option.fold ~none:true ~some:(fun slot -> not (Resolved.uses slot body)) slot ->
    (* AnTT finds the type of a pair from its uses, and there are none. *)
    Printf.sprintf "(%s.bind {A = %s} %s (λ %s. %s))" impl (Spelling.ty (Resolved.ty a)) (expression a) (local slot) (expression body)
  | Bind (slot, a, body) -> bind a (local slot) (expression body)
  | Is { tag; operand } -> bind operand "v₀" (Printf.sprintf "%s.value (%s v₀)" impl (Eliminators.test (Resolved.ty operand) tag))
  | Field { index; base } -> bind base "v₀" (Printf.sprintf "%s.value (%s v₀)" impl (Layouts.projection (Resolved.ty base) index))
  | Record { tag; base; fields } ->
    let values = Option.to_list base @ List.filter_map Fun.id fields in
    let names = List.mapi (fun i _ -> Text.indexed "part" i) values in
    let kept i = Text.app (Layouts.projection e.source.ty i) [ List.hd names ] in
    let rec parts i names fields =
      match fields, names with
      | [], _ -> []
      | None :: rest, _ -> kept i :: parts (i + 1) names rest
      | Some _ :: rest, name :: names -> name :: parts (i + 1) names rest
      | Some _ :: _, [] -> assert false in
    let supplied = if base = None then names else List.tl names in
    let row = value (built e.source.ty tag (parts 0 supplied fields)) in
    List.fold_right2 bind values names row
  | Assert (test, body) -> Text.app (gate ^ ".require") [ expression test; expression body ]
  | Succeed e -> Text.app "Parallel.success" [ expression e ]
  | Fail message ->
    let bytes = List.map (fun c -> Parallel.number (Z.of_int (Char.code c))) (List.of_seq (String.to_seq message)) in
    Printf.sprintf "(Parallel.failure %s (%s))" position (String.concat " ∷ " (bytes @ [ "[]" ]))
  | Unreachable _ -> Printf.sprintf "(%s.stop {A = %s})" gate (Spelling.ty e.source.ty)
  | Again { callee; guard; args } ->
    (* AnTT has to see that a variable is passed on as it is, because it may be the smaller part. *)
    let name i (arg : Resolved.expr) = match arg.node with Var slot -> named slot | _ -> Text.indexed "a" i in
    let bind (arg : Resolved.expr) name rest = match arg.node with Var _ -> rest | _ -> bind arg name rest in
    let names = List.mapi name args in
    let call = Text.app (again callee) (low :: high :: names) in
    let require guard = Text.app "Checked.require" [ guarding guard args names; call ] in
    List.fold_right2 bind args names (Option.fold ~none:call ~some:require guard)
  | Call { callee; types; guard; args; library } ->
    let names = List.mapi (fun i _ -> Text.indexed "a" i) args in
    let invoke (d : Resolved.definition) types =
      let types = List.map Spelling.ty types in
      let made = makes d.func in
      let name = if checked && not made then run d.func.name else d.func.name in
      let whole call = if made then Text.app "Direct.finish" [ call ] ^ (if checked then "" else ".0") else call in
      let visible name = whole @@ Text.app (Spelling.instance name types) (Promise.values d.given @ (low :: high :: names)) in
      match library with
      | Some l when Promise.promised l d ->
        (* The caller received this function as an argument. *)
        let call = Text.app (Promise.value (Promise.of_library l d)) (types @ (low :: high :: names)) in
        if checked then call else call ^ ".0"
      | Some l -> visible (Promise.interface l.library ^ "." ^ name)
      | None -> visible name in
    let call = invoke callee types in
    let call =
      match guard with
      | None -> call
      | Some ({ func; _ } as guard) ->
        (* The condition can have its own type parameters. *)
        let inputs = List.map Resolved.ty args in
        Text.app (gate ^ ".require") [ invoke guard (Instance.test func inputs); call ] in
    List.fold_right2 bind args names call

(* What a function that isn't a plain computation stands for: its type and its definition. *)
let plan ~parameters (f : func) (body : Resolved.body) =
  let expression ?position = expression ?position ~checked:true in
  let length array = local (Some array) ^ ".0" in
  let element = match f.output with Data (_, [ t ]) -> t | t -> Fragment.element t in
  let position = function None -> Target.position | slot -> local slot in
  let each array callback =
    let kind, settings =
      match traversal f with
      | Some { operation = Parallel s; _ } when supplied s <> [] -> "Parallel.Request ", []
      | Some { operation = Parallel s; _ } -> "Parallel.Plan ", [ Parallel.setting s.jobs; Parallel.setting s.grain ]
      | _ -> "Direct.Plan ", [] in
    kind ^ Spelling.ty element, Text.product ((length array :: settings) @ [ callback ]) in
  match body with
  | Compute _ -> invalid_arg "Model.plan"
  | Each { array; index; item } ->
    let position = position index in
    each array (Printf.sprintf "(λ %s. %s)" position (expression ~position item))
  | Map { array; mapped } -> each array (Data_map.callback mapped (local (Some array)))
  | Fold { array; seed; index; accumulator; step } ->
    let step = Printf.sprintf "(λ %s %s. %s)" (local (Some index)) (local (Some accumulator)) (expression step) in
    "Fold.Plan " ^ Spelling.ty f.output, Text.product [ length array; expression seed; step ]
  | Search { search; array; index; test } ->
    let subject = if search = First_item then local (Some array) else length array in
    let scan = Text.product [ subject; Printf.sprintf "(λ %s. %s)" (local (Some index)) (expression test) ] in
    (match search with
     | Any | All -> "Decision.Plan", Text.product [ string_of_bool (Search.stops_at search); scan ]
     | First_item -> "Found.Plan " ^ Spelling.ty element, scan
     | First_index -> "Direct.Plan Bool", scan)
  | Entry { validator; worker; _ } ->
    let call (d : Resolved.definition) = Text.app d.func.name (Promise.values d.given @ (low :: high :: parameters)) in
    (Entry.names worker.func).plan ^ " " ^ Spelling.ty (Fragment.element element), Text.product [ call validator; call worker ]

(* Where the definition goes. The code of a library also shows its callers the checked programs,
   and a rule in its interface can use a private function. *)
type place = Code | Library_code | Interface_file

(* The functions of a group. A program with checks comes first, and then the one that the claims are about. AnTT doesn't
   unfold the program of a [folded] one by itself. *)
let block ?(place = Code) ?(folded = []) ~layouts ~checked group =
  let func ({ func = f; body; given; structure; _ } : Resolved.definition) =
    let access = if f.public || place = Interface_file then "pub " else "" in
    let stays = List.mem f.name folded in
    let arguments = Spelling.parameters f.arity in
    let types = List.map (Printf.sprintf "{%s : Type 0}") arguments
      @ List.map (fun (x, ty) -> Printf.sprintf "(%s : %s)" x ty) (Promise.functions given) @ [ "ℤ"; "ℤ" ] @ List.map Spelling.ty f.inputs in
    let parameters =
      List.mapi (fun i p -> match Resolved.slot p with None -> Text.indexed "z" i | slot -> local slot) f.params in
    let bound = String.concat " " (Promise.values given @ (low :: high :: parameters)) in
    let define access name result value =
      Printf.sprintf "%s%s : %s → %s\n%s %s =\n  %s" access name (String.concat " → " types) result
        (Spelling.instance name arguments) bound value in
    let result = Spelling.ty f.output in
    match body with
    | Compute e when checked ->
      let helper = run f.name in
      let program = "Checked.Program " ^ result in
      let access' = if stays then "pub " else if place = Code then "" else access in
      let by_cases { Resolved.places; cases } =
        let given = Promise.values given in
        let instance name = Spelling.instance (run name) arguments in
        let head = instance f.name and again name = Text.app (instance name) given in
        let clause (shapes, body) =
          (* The patterns, and the values that the body has under one name. *)
          let next = ref 0 in
          let rec spell ~whole (s : Resolved.shape) =
            match s.made with
            | None when s.slot = None && whole -> incr next; Text.indexed "w" (!next - 1), []
            | None -> local s.slot, []
            | Some (tag, parts) ->
              let used = Option.fold ~none:false ~some:(fun slot -> Resolved.uses slot body) s.slot in
              let names, wholes = List.split (List.map (spell ~whole:(whole || used)) parts) in
              let value = Eliminators.construct tag names in
              value, (if used then [ Option.get s.slot, value ] else []) @ List.concat wholes in
          let values, wholes = List.split (List.map (spell ~whole:false) shapes) in
          let wholes = List.concat wholes in
          (* AnTT sees that a part gets smaller if the call names its constructor again. *)
          let passes slot (e : Resolved.expr) = match e.node with
            | Again { args; _ } -> List.exists (fun (arg : Resolved.expr) -> arg.node = Var slot) args
            | _ -> false in
          let built_again, wholes = List.partition (fun (slot, _) -> Resolved.exists (passes slot) body) wholes in
          let bind (slot, value) body = Printf.sprintf "(Checked.bind (Checked.value %s) (λ %s. %s))" value (local (Some slot)) body in
          let body = List.fold_right bind wholes (expression ~again ~built_again ~checked body) in
          let parameters = List.mapi (fun i x -> Option.value (List.assoc_opt i (List.combine places values)) ~default:x) parameters in
          Printf.sprintf "%s =\n  %s" (String.concat " " ((head :: given) @ (low :: high :: parameters))) body in
        String.concat "\n" (Printf.sprintf "%s%s : %s → %s" access' helper (String.concat " → " types) program :: List.map clause cases) in
      let recursive () =
        let name = steps f.name in
        let head = Spelling.instance name arguments and given = Promise.values given in
        let count = List.length arguments + List.length given in
        let before = List.filteri (fun i _ -> i < count) types and after = List.filteri (fun i _ -> i >= count) types in
        let again _ = Text.app head (given @ [ left ]) in
        let clause steps parameters body = String.concat " " ((head :: given) @ [ steps ] @ parameters) ^ " = " ^ body in
        String.concat "\n"
          [ Printf.sprintf "pub %s : %s → %s" name (String.concat " → " (before @ [ "ℕ" ] @ after)) program;
            clause "zero₀" (List.map (fun _ -> "_") (low :: high :: parameters)) "Checked.stop";
            clause (Text.app "suc₀" [ left ]) (low :: high :: parameters) ("\n  " ^ expression ~again ~checked e) ]
        ^ "\n\n",
        Text.app head (given @ [ total layouts (List.combine f.inputs parameters); low; high ] @ parameters) in
      let before, own =
        match structure with
        | Some structure -> "", by_cases structure
        | None ->
          let before, body = if f.recursive then recursive () else "", expression ~checked e in
          before, define access' helper program body in
      before, Some own, define access f.name ("Machine.Calc " ^ result) (Printf.sprintf "(%s %s).0" (Spelling.instance helper arguments) bound)
    | Compute e -> "", None, define access f.name ("Machine.Calc " ^ result) (expression ~checked e)
    | _ -> let ty, value = plan ~parameters f body in "", None, define access f.name ty value in
  let abbreviated = not (List.exists (fun (d : Resolved.definition) -> List.mem d.func.name folded) group) in
  let parts = List.map func group in
  let before = String.concat "" (List.map (fun (before, _, _) -> before) parts) in
  let own = List.filter_map (fun (_, own, _) -> own) parts in
  let public = List.map (fun (_, _, public) -> "abbrev " ^ public) parts in
  before ^ String.concat "\n\n" ((if own = [] then [] else [ Blocks.write ~abbreviated own ]) @ public)
