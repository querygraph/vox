(* When may a function make its calls to restricted functions?

   The answer is a Boolean function with the same shape, called the gate. It keeps
   conditionals, matches and the short-circuit operators lazy, so it only asks about calls
   that are reached. No condition at all is [None]. *)
open Program

let truth like = { like with term = Make ({ family = "bool"; tag = "true" }, []); ty = bool }

let both like a b =
  match a, b with
  | None, other | other, None -> other
  | Some a, Some b -> Some { like with term = Primitive { name = "&&"; family = None; args = [ a; b ]; wraps = false }; ty = bool }

let branch like test a b =
  match a, b with
  | None, None -> None
  | _ ->
    let answer = Option.value ~default:(truth like) in
    Some { like with term = If (test, answer a, answer b); ty = bool }

let prepare_function ~file restricted f =
  let sites = ref [] in
  let fail (e : expr) message = Issue.unsupported ~file e.span "%s" message in
  let rec all like items = List.fold_left (fun known e -> both like known (rule e)) None items
  and rule e =
    let of_type_bool term = { e with term; ty = bool } in
    match e.term with
    | Var _ | Not | Integer _ | Text _ -> None
    | Function name ->
      if List.mem_assoc name restricted then
        fail e "wrap this restricted function in a checked, total helper before passing it";
      None
    | Lambda (_, body) -> closure e [ body ]
    | Cases cases -> closure e (List.concat_map (fun c -> Option.to_list c.guard @ [ c.body ]) cases)
    | Let (pattern, value, body) ->
      let first = rule value in
      let rest = Option.map (fun body -> of_type_bool (Let (pattern, value, body))) (rule body) in
      both e first rest
    | Match (subject, cases) ->
      let first = rule subject in
      let rest = Option.map (fun cases -> of_type_bool (Match (subject, cases))) (rule_cases cases) in
      both e first rest
    | If (test, a, b) ->
      let first = rule test in
      let a = rule a in
      let b = rule b in
      both e first (branch e test a b)
    | Primitive { name = "&&" | "||" as name; args = [ a; b ]; _ } ->
      let first = rule a in
      let second = rule b in
      both e first (if name = "&&" then branch e a second None else branch e a None second)
    | Record { base; fields; _ } -> all e (Option.to_list base @ List.filter_map Fun.id fields)
    | Field { base; _ } -> rule base
    | Call (name, args) ->
      let inputs = all e args in
      (match List.assoc_opt name restricted with
       | None -> inputs
       | Some needs ->
         sites := { callee = name; site = e.span; needs } :: !sites;
         both e inputs (Some (of_type_bool (Call (needs, args)))))
    | Make (_, args) | Primitive { args; _ } | Pair args | Apply (_, args) | Import { args; _ } -> all e args
    | Schedule_call _ | Traverse _ | Raise _ | Smallest | Largest | Assert _ | Unreachable _ | Empty_option ->
      fail e "unknown operation in a preconditioned data module"
  (* The callee decides whether to run a closure, so don't assume that its calls are safe. *)
  and closure e bodies =
    if all e bodies <> None then fail e "put restricted calls in a named helper with a checked domain";
    None
  and rule_cases cases =
    let arm c =
      let admitted = Option.bind c.guard rule in
      let body = rule c.body in
      let needed = admitted <> None || body <> None in
      let admitted = if admitted = None then c.admitted else admitted in
      needed, { c with admitted; body = Option.value body ~default:(truth c.body) } in
    let arms = List.map arm cases in
    if List.exists fst arms then Some (List.map snd arms) else None
  in
  let body =
    match f.body with
    | Function_cases cases -> Option.map (fun cases -> Function_cases cases) (rule_cases cases)
    | Expression e -> Option.map (fun e -> Expression e) (rule e) in
  match body with
  | None -> f
  | Some body ->
    let gate = { f with body; recursive = false; output = bool; name = "admit₀" ^ f.name } in
    { f with gate = Some gate; sites = List.rev !sites }

let prepare ~file declarations =
  let restriction f = Option.map (fun r -> f.name, r.predicate) (rule Requires f) in
  match List.filter_map restriction (functions declarations) with
  | [] -> declarations
  | restricted ->
    let gate = function Function_def f -> Function_def (prepare_function ~file restricted f) | d -> d in
    List.map gate declarations
