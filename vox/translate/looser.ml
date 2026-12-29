(* A function for any type asks less of its inputs than a caller may know. The names in a list of
   ['a] with [string * 'a] have to fit, but nothing is said about the ['a]. A caller with a list of
   [string * t] knows that each [t] fits as well. So its proof is turned into the smaller one here. *)
open Program

(* The two conditions on a value of a declared type, and what to do for each type parameter. *)
type change = { from : ty -> string; into : ty -> string; parameter : int -> string }

let nothing = "Machine.free"
let condition ?generic layouts ty = Option.value (Layouts.validity ?generic layouts ty) ~default:nothing
let other = Text.indexed "Q"
let name d = "looser₀" ^ d

(* A value between two limits, with a proof of the first condition. *)
type known = { limits : string list; value : string; proof : string }

(* The proof of the second condition. AnTT must know the type of a function that is applied, so this only
   writes one as an argument. [depth] tells the positions in an array of arrays apart. *)
let rec turn ?(depth = 0) change ty { limits; value; proof } =
  let known = limits @ [ value; proof ] in
  if change.from ty = change.into ty then proof
  else if change.into ty = nothing then "tt"
  else
    match ty with
    | Param i -> Text.app (change.parameter i) known
    | ty when Fragment.array ty ->
      let i = Text.indexed "i" depth and j = Text.indexed "j" depth in
      let cell = turn ~depth:(depth + 1) change (Fragment.element ty) { limits; value = Printf.sprintf "(%s.1 %s %s)" value i j; proof = Printf.sprintf "(%s.1 %s %s)" proof i j } in
      Printf.sprintf "(%s.0, (λ %s %s. %s))" proof i j cell
    | Data ("option", [ item ]) ->
      Text.app "Choice.looser" (Printf.sprintf "{P = %s} {Q = %s}" (change.from item) (change.into item) :: turning change item :: known)
    | Tuple parts ->
      let part i t = turn ~depth change t { limits; value = Text.app (Layouts.projection ty i) [ value ]; proof = Printf.sprintf "%s.%d" proof i } in
      Text.product (List.mapi part parts)
    | Data (d, args) ->
      let conditions i t = Printf.sprintf "{%s = %s} {%s = %s}" (Layouts.parameter i) (change.from t) (other i) (change.into t) in
      Text.app (name d) (List.mapi conditions args @ List.map (turning change) args @ known)
    | Arrow _ | Capability _ -> invalid_arg "Looser.turn"

(* The same for any value. *)
and turning change ty = Printf.sprintf "(λ l₀ r₀ v₀ e₀. %s)" (turn change ty { limits = [ "l₀"; "r₀" ]; value = "v₀"; proof = "e₀" })

(* What a call with these types has to do for an input that is declared as [ty], if anything. *)
let call layouts ~types ty =
  let change = { from = (fun t -> condition layouts (Instance.apply types t)); into = condition layouts; parameter = (fun _ -> invalid_arg "Looser.call") } in
  if change.from ty = change.into ty || change.into ty = nothing then None else Some (turn change ty)

(* The lemma for a declared type goes from a condition [P₀] on each parameter to [Q₀]. *)
let lemma layouts (d : data) =
  let all f = String.concat "" (List.init d.data_arity f) in
  let conditions letter = all (fun i -> " " ^ letter i) in
  let from = condition ~generic:true layouts in
  let renamed word = Option.fold ~none:word ~some:other (List.find_index (( = ) word) (List.init d.data_arity Layouts.parameter)) in
  let change = { from; into = (fun ty -> Text.map_tokens renamed (from ty)); parameter = Text.indexed "h" } in
  let ty = Layouts.general d in
  let premise i = Printf.sprintf "((lo₀ hi₀ : ℤ) (x₀ : %s) → %s lo₀ hi₀ x₀ → %s lo₀ hi₀ x₀) → " (Spelling.ty (Param i)) (Layouts.parameter i) (other i) in
  let signature =
    Printf.sprintf "pub %s : %s%s%s(lo₀ hi₀ : ℤ) (x₀ : %s) → fits₀%s%s lo₀ hi₀ x₀ → fits₀%s%s lo₀ hi₀ x₀" (name d.data_name) (Eliminators.given d)
      (all (fun i -> Printf.sprintf "{%s %s : ℤ → ℤ → %s → Type 0} → " (Layouts.parameter i) (other i) (Spelling.ty (Param i))))
      (all premise) (Spelling.ty ty) d.data_name (conditions Layouts.parameter) d.data_name (conditions other) in
  let left value =
    let bound i = let p = Layouts.parameter i and q = other i in Printf.sprintf " {%s = %s} {%s = %s}" p p q q in
    Printf.sprintf "%s%s%s low₀ high₀ %s e₀ = " (name d.data_name) (all bound) (all (fun i -> " " ^ change.parameter i)) value in
  let row (v : variant) =
    let record = d.record <> None in
    let value i = if record then Printf.sprintf "(%s x₀)" (Layouts.projection ty i) else Text.indexed "x" i in
    let part i field proof = Option.map (fun proof -> turn change field { limits = [ "low₀"; "high₀" ]; value = value i; proof }) proof in
    let parts = List.filter_map Fun.id (List.mapi (fun i (field, proof) -> part i field proof) (List.combine v.fields (Layouts.parts_fit layouts ty v.variant "e₀"))) in
    left (if record then "x₀" else Eliminators.construct v.variant (List.mapi (fun i _ -> value i) v.fields))
    ^ match parts with [] -> "tt" | [ part ] -> part | parts -> Text.product parts in
  String.concat "\n" (signature :: List.map row d.variants)

(* The lemmas that the [used] proofs mention, each after those that it uses itself. *)
let blocks layouts used =
  let blocks = [ Layouts.list ] :: List.filter (fun block -> not (List.memq Layouts.list block)) layouts in
  let mentions d text = List.exists (fun word -> word = name d.data_name) (String.split_on_char ' ' (Text.map_tokens (fun w -> " " ^ w ^ " ") text)) in
  let add block (texts, found) =
    if not (List.exists (fun d -> List.exists (mentions d) texts) block) then texts, found
    else let lemmas = List.map (lemma layouts) block in lemmas @ texts, Blocks.write lemmas :: found in
  if used = [] then [] else snd (List.fold_right add blocks (used, []))
