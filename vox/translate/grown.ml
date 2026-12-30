(* A proof that one more step doesn't change what a function returns.

   A function that counts its steps has no result when they run out. With enough of them, its
   definition is an equation, but AnTT can't see that by itself. The proof has the shape of the
   program: each part comes with fewer steps, with more, and with the reason why its result stays
   the same. The library calls that [Steps.Grown]. A part that doesn't call the function is [still]. *)
open Program

let name f = "more₀_" ^ f

(* The largest number of a variable in the program. *)
let rec last_slot (e : Resolved.expr) =
  let own = match e.node with
    | Var slot | Bind (Some slot, _, _) -> [ slot ]
    | Switch { arms; _ } -> List.concat_map (fun (_, slots, _) -> List.filter_map Fun.id slots) arms
    | _ -> [] in
  List.fold_left max 0 (own @ List.map last_slot (Resolved.children e))

let program ~func:(f : func) ~parameters (e : Resolved.expr) =
  let slots = ref (List.fold_left max (last_slot e) parameters) in
  let fresh () = incr slots; !slots in
  let local slot = Model.local (Some slot) in
  let changes = Resolved.exists (fun (e : Resolved.expr) -> match e.node with Again _ | Otherwise _ -> true | _ -> false) in
  let grow value name rest = Printf.sprintf "(Steps.grow %s (λ %s. %s))" value name rest in
  let rec go (e : Resolved.expr) =
    if not (changes e) then Text.app "Steps.still" [ Model.expression ~checked:true e ]
    else
      match e.node with
      | Otherwise label -> Text.indexed "otherwise" label
      | Share { label; default; body } ->
        Printf.sprintf "(Choice.share %s (λ %s. %s))" (go default) (Text.indexed "otherwise" label) (go body)
      | Bind (slot, a, body) -> grow (go a) (Model.local slot) (go body)
      | Choose (test, yes, no) -> grow (go test) "u₀" (Text.app "Steps.chosen" [ "u₀"; go yes; go no ])
      | Assert (test, body) -> grow (go test) "u₀" (Text.app "Steps.assured" [ "u₀"; go body ])
      | Switch { subject; arms } ->
        let arm (_, slots, body) =
          if slots = [] then go body else Printf.sprintf "(λ %s. %s)" (String.concat " " (List.map Model.local slots)) (go body) in
        grow (go subject) "u₀" (String.concat " " (Eliminators.grown (Resolved.ty subject) :: "u₀" :: List.map arm arms))
      | Again { guard; args; _ } -> named args (fun args ->
        let texts = List.map (fun (arg : Resolved.expr) -> match arg.node with Var slot -> local slot | _ -> assert false) args in
        let at name steps = Text.app (Spelling.instance name (Spelling.parameters f.arity)) (steps :: Target.low :: Target.high :: texts) in
        let steps = at (Model.steps f.name) in
        let call = Text.product [ steps Model.left; Text.product [ steps (Text.app "suc₀" [ Model.left ]); at (name f.name) Model.left ] ] in
        let require guard = grow (Text.app "Steps.still" [ Model.guarding guard args texts ]) "u₀" (Text.app "Steps.assured" [ "u₀"; call ]) in
        Option.fold ~none:call ~some:require guard)
      | Apply (head, args) -> named args (fun args -> still { e with node = Apply (head, args) })
      | _ ->
        (* Everything else runs its parts in order, and then doesn't call the function. *)
        let parts = ref [] in
        let keep (part : Resolved.expr) =
          let slot = fresh () in
          parts := (slot, part) :: !parts;
          { part with node = Resolved.Var slot } in
        let rest = Resolved.map keep e in
        List.fold_left (fun rest (slot, part) -> grow (go part) (local slot) rest) (still rest) !parts
  and still e = Text.app "Steps.still" [ Model.expression ~checked:true e ]
  and named args follow =
    let name (arg : Resolved.expr) = match arg.node with
      | Var _ -> arg, None
      | _ -> let slot = fresh () in { arg with node = Var slot }, Some (slot, arg) in
    let args, parts = List.split (List.map name args) in
    let bind part rest = match part with Some (slot, part) -> grow (go part) (local slot) rest | None -> rest in
    List.fold_right bind parts (follow args) in
  go e

(* Can this function have such a proof? It has to call only itself. *)
let possible (d : Resolved.definition) =
  d.func.recursive && d.structure = None && d.given = [] && List.length d.group = 1 && (match d.body with Compute _ -> true | _ -> false)

let block ~folded (d : Resolved.definition) =
  let f = d.func in
  let e = match d.body with Compute e -> e | _ -> invalid_arg "Grown.block" in
  let parameters = List.mapi (fun i p -> match Resolved.slot p with None -> Text.indexed "z" i | slot -> Model.local slot) f.params in
  let inputs = List.map2 (fun x ty -> Printf.sprintf "(%s : %s)" x (Spelling.ty ty)) parameters f.inputs in
  let types = Spelling.parameters f.arity in
  let head = Spelling.instance (name f.name) types and implicit = List.map (Printf.sprintf "{%s : Type 0} ") types in
  let at steps = Text.app (Spelling.instance (Model.steps f.name) types) (steps :: Target.low :: Target.high :: parameters) in
  let more = Text.app "suc₀" [ Model.left ] in
  Printf.sprintf "pub %s : %s(%s : ℕ) (%s %s : ℤ) %s → Steps.Under %s %s\nunfolding %s\n%s zero₀ %s = λ k₀ h₀. absurd h₀\n%s %s %s =\n  %s.1.1"
    (name f.name) (String.concat "" implicit) Model.left Target.low Target.high (String.concat " " inputs) (at Model.left) (at more) (String.concat " " (Model.steps f.name :: List.map Model.run folded))
    head (String.concat " " (List.map (fun _ -> "_") (Target.low :: Target.high :: parameters)))
    head more (String.concat " " (Target.low :: Target.high :: parameters)) (program ~func:f ~parameters:(List.filter_map Resolved.slot f.params) e)
