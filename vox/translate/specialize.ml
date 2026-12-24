(* A copy of a generic function for each type that the module uses it with.

   [join : 'a list -> 'a list -> 'a list] says nothing about its elements. In a call with lists of
   integers, the prover for arithmetic has to know that they still fit after the call, and a law
   about [join] on orders has to name a function on orders. So such a call goes to a copy of [join]
   with these types. The author's function stays, for other modules. *)
open Program

let closed ty = not (Fragment.exists_type (function Param _ -> true | _ -> false) ty)

(* The functions to copy: a generic one that calls itself, or another one of these. Without a
   call like that, a function is read at the place of the call anyway. Functions that call each
   other stay as they are, and so do those that use them. *)
let generic all =
  let calls f = List.filter_map (fun e -> match e.term with Call (name, _) -> Some name | _ -> None) (expressions f) in
  let add (found, before, whole) (f : func) =
    let mine = List.filter (( <> ) f.name) (calls f) in
    let whole = if List.exists (fun name -> List.mem name whole || not (List.mem name before)) mine then f.name :: whole else whole in
    let plain =
      f.arity > 0 && (not (List.mem f.name whole)) && f.check = None && f.law = None && f.rules = [] && f.gate = None
      && f.labels = None && f.owner = None && traversal f = None in
    let found = if plain && (f.recursive || List.exists (fun name -> List.mem_assoc name found) mine) then (f.name, f) :: found else found in
    found, f.name :: before, whole in
  let found, _, _ = List.fold_left add ([], [], []) (functions all) in
  found

let rec word = function
  | Data (name, args) -> String.concat Text.inner_dot (name :: List.map word args)
  | Tuple parts -> String.concat Text.inner_dot ("tuple" :: List.map word parts)
  | Arrow _ | Param _ | Capability _ -> "function"

type copy = { of_ : string; types : ty list; name : string }

let declarations all =
  let generic = generic all in
  let copies = ref [] in
  let copy name types =
    match List.find_opt (fun c -> c.of_ = name && c.types = types) !copies with
    | Some c -> c.name
    | None ->
      let plain = String.concat Text.inner_dot (name :: List.map word types) in
      let taken own = List.exists (fun c -> c.name = own) !copies in
      let rec free i = let own = plain ^ string_of_int i in if taken own then free (i + 1) else own in
      let own = if taken plain then free 2 else plain in
      copies := { of_ = name; types; name = own } :: !copies;
      own in
  (* Send the calls to copies. Only the functions in [before] can still get one. *)
  let redirect before f =
    let rec go e =
      let e = map_children go e in
      match e.term with
      | Call (name, args) when List.mem name before ->
        (match Instance.arguments ~admissible:closed (List.assoc name generic) (List.map (fun a -> a.ty) args) e.ty with
         | Some types -> { e with term = Call (copy name types, args) }
         | None -> e)
      | _ -> e in
    { f with body = map_body go f.body } in
  let instance (f : func) { types; name; _ } =
    let func other = if other = f.name then name else other in
    let made = Rename.func { Rename.nothing with ty = Instance.apply types; func } f in
    { made with arity = 0; public = false; inside = Some (Option.value f.inside ~default:f.name); generic = Some f.name; reach = Private; sites = [] } in
  (* A function comes after those that it calls. So go from the last one to the first, and each
     copy that is needed is known when its own function comes. *)
  let step d (before, rest) =
    match d with
    | Data_type _ -> before, d :: rest
    | Function_def f ->
      let before = List.filter (( <> ) f.name) before in
      let own = redirect before f in
      let mine = List.filter (fun c -> c.of_ = f.name) !copies in
      let made = List.rev_map (fun c -> Function_def (redirect before (instance f c))) mine in
      before, (Function_def own :: made) @ rest in
  if generic = [] then all else snd (List.fold_right step all (List.map fst generic, []))
