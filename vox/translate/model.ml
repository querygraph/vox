(* The generated AnTT program for a function on machine integers. Every operation names the
   conditions that make it safe, so a proof about the program covers them all. *)
open Program

let low = Target.low
let high = Target.high

let local = function Some slot -> Text.indexed "x" slot | None -> "_"
let claim f = (if f.rules <> [] then "contract_" else if f.check <> None then "check_" else "safe_") ^ f.name

(* Name the operand and each sum once, and say that the last one is the product. *)
let multiply ~factor ~swapped operand =
  let names = ref [ Text.indexed "m" 0, operand ] in
  let sum op a b =
    let name = Text.indexed "m" (List.length !names) in
    names := (name, Printf.sprintf "(Machine.checked %s %s (Machine.%s %s %s))" low high op a b) :: !names;
    name in
  let x = Text.indexed "m" 0 in
  let z = Resolved.scale ~zero:Term.origin ~plus:(sum "plus") ~minus:(sum "minus") factor x in
  let y = Term.show (Digits.literal factor) in
  let a, b = if swapped then y, x else x, y in
  let answer = Printf.sprintf "(Machine.expect (Product.Exact %s %s %s) %s)" a b z z in
  List.fold_left (fun rest (name, value) -> Printf.sprintf "(Machine.bind %s (λ %s. %s))" value name rest) answer !names

let rec expression (e : Resolved.expr) =
  let value text = Printf.sprintf "(Machine.value %s)" text in
  let bind a name body = Printf.sprintf "(Machine.bind %s (λ %s. %s))" (expression a) name body in
  let apply name args = Text.app ("Machine." ^ name) (List.map expression args) in
  let bounded name args = Text.app ("Machine." ^ name) (low :: high :: List.map expression args) in
  match e.node with
  | Integer n -> value (Term.show (Digits.literal n))
  | Boolean b -> value (string_of_bool b)
  | Var slot -> value (local (Some slot))
  | Limit step -> value (if step = Down then low else high)
  | Step { step; wraps; operand } ->
    bounded (match wraps, step with
      | false, Up -> "inc" | false, Down -> "dec" | true, Up -> "wrapInc" | true, Down -> "wrapDec") [ operand ]
  | Arithmetic { op; wraps; left; right } ->
    bounded (match wraps, op with
      | false, Plus -> "add" | false, Minus -> "sub" | true, Plus -> "wrapAdd" | true, Minus -> "wrapSub")
      [ left; right ]
  | Scale { factor; swapped; operand } -> multiply ~factor ~swapped (expression operand)
  | Divide (a, b) -> Text.app "Quotient.divide" [ expression a; expression b ]
  | Compare (op, a, b) -> apply (match op with Less -> "less" | At_most -> "atMost" | Equal -> "equal") [ a; b ]
  | Choose (a, b, c) -> apply "choose" [ a; b; c ]
  | Length a -> apply "size" [ a ]
  | Read (a, i) when Fragment.option e.source.ty ->
    Printf.sprintf "(Machine.bind %s (λ u₀. (Choice.observe u₀)))" (apply "read" [ a; i ])
  | Read (a, i) -> apply "read" [ a; i ]
  | Optional None ->
    let payload = match e.source.ty with Data (_, [ t ]) -> t | t -> t in
    value (Text.app "Choice.absent" [ Spelling.ty payload ])
  | Optional (Some a) -> bind a "u₀" "Machine.value (some₀ u₀)"
  | Otherwise -> "otherwise₀"
  | Match { subject; none; payload; some; shared } ->
    let branch = Printf.sprintf "Choice.branch u₀ %s (λ %s. %s)" (expression none) (local payload) (expression some) in
    let choice = bind subject "u₀" branch in
    (match shared with
     | None -> choice
     | Some default -> Printf.sprintf "(Choice.share %s (λ otherwise₀. %s))" (expression default) choice)
  | Bind (slot, a, body) -> bind a (local slot) (expression body)
  | Field { record; index; base } ->
    bind base "v₀" (Printf.sprintf "Machine.value (%s v₀)" (Records.projection record index))
  | Record { record; base; fields } ->
    let values = Option.to_list base @ List.filter_map Fun.id fields in
    let names = List.mapi (fun i _ -> Text.indexed "part" i) values in
    let kept i = Text.app (Records.projection record i) [ List.hd names ] in
    let rec parts i names fields =
      match fields, names with
      | [], _ -> []
      | None :: rest, _ -> kept i :: parts (i + 1) names rest
      | Some _ :: rest, name :: names -> name :: parts (i + 1) names rest
      | Some _ :: _, [] -> assert false in
    let supplied = if base = None then names else List.tl names in
    let row = value (Printf.sprintf "(%s)" (String.concat " " (Records.tag record :: parts 0 supplied fields))) in
    List.fold_right2 bind values names row
  | Assert (test, body) -> Text.app "Contract.require" [ expression test; expression body ]
  | Unreachable _ -> Printf.sprintf "(Contract.stop {A = %s})" (Spelling.ty e.source.ty)
  | Call { callee; types; guard; args } ->
    let names = List.mapi (fun i _ -> Text.indexed "a" i) args in
    let invoke name types =
      Text.app (Spelling.instance name (List.map Spelling.ty types)) (low :: high :: names) in
    let call = invoke callee.func.name types in
    let call =
      match guard with
      | None -> call
      | Some { func; _ } ->
        (* The condition can have its own type parameters. *)
        let admissible t = Fragment.value (Fragment.element t) in
        let inputs = List.map Resolved.ty args in
        match Instance.arguments ~admissible func inputs bool with
        | Some types -> Text.app "Contract.require" [ invoke func.name types; call ]
        | None -> failwith ("inconsistent precondition for " ^ callee.func.name) in
    List.fold_right2 bind args names call

let func ({ func = f; body; _ } : Resolved.definition) =
  let access = if f.public then "pub " else "" in
  let parameters = Spelling.parameters f.arity in
  let types = List.map (Printf.sprintf "{%s : Type 0}") parameters @ [ "ℤ"; "ℤ" ] @ List.map Spelling.ty f.inputs in
  let name i p = match Resolved.slot p with None -> Text.indexed "z" i | slot -> local slot in
  Printf.sprintf "abbrev %s%s : %s → Machine.Calc %s\n%s %s =\n  %s" access f.name (String.concat " → " types)
    (Spelling.ty f.output) (Spelling.instance f.name parameters)
    (String.concat " " (low :: high :: List.mapi name f.params)) (expression body)
