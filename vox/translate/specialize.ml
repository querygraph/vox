(* A copy of a generic function for each type that the module uses it with.

   [join : 'a list -> 'a list -> 'a list] says nothing about its elements. In a call with lists of
   integers, the prover for arithmetic has to know that they still fit after the call, and a law
   about [join] on orders has to name a function on orders. So such a call goes to a copy of [join]
   with these types. The author's function stays, for other modules.

   A property about [join] on any list then says nothing about the copy. With [laws], it is copied for
   the same types. *)
open Program

let closed ty = not (Fragment.exists_type (function Param _ -> true | _ -> false) ty)

(* The functions to copy: a generic one that calls itself, or another one of these. Without a
   call like that, a function is read at the place of the call anyway. Functions that call each
   other stay as they are, and so do those that use them. A rule names the author's function, so a
   call of that one can't go to a copy. *)
let generic all =
  let rules = List.concat_map (fun (f : func) -> List.map (fun (_, r) -> r.predicate) f.rules) (functions all) in
  let calls f = List.filter_map (fun e -> match e.term with Call (name, _) -> Some name | _ -> None) (expressions f) in
  let add (found, before, whole) (f : func) =
    let mine = List.filter (( <> ) f.name) (calls f) in
    let whole = if List.exists (fun name -> List.mem name whole || not (List.mem name before)) mine || (f.recursive && List.mem f.name rules) then f.name :: whole else whole in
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

(* The name of a new copy of [name]. *)
let named copies name types =
  let plain = String.concat Text.inner_dot (name :: List.map word types) in
  let taken own = List.exists (fun c -> c.name = own) copies in
  let rec free i = let own = plain ^ string_of_int i in if taken own then free (i + 1) else own in
  { of_ = name; types; name = (if taken plain then free 2 else plain) }

(* The program with these copies and all that they need, and a list of them all. *)
let with_copies generic start all =
  let copies = ref start in
  let copy name types =
    match List.find_opt (fun c -> c.of_ = name && c.types = types) !copies with
    | Some c -> c.name
    | None ->
      let made = named !copies name types in
      copies := made :: !copies;
      made.name in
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
  let made = snd (List.fold_right step all (List.map fst generic, [])) in
  made, !copies

(* A property of any types, without conditions. *)
let is_law (f : func) = f.arity > 0 && f.check <> None && f.law = None && f.rules = [] && f.gate = None && f.owner = None

(* The types for which this property is about one of the copies. *)
let types_of generic copies (f : func) =
  let about e =
    match e.term with
    | Call (name, args) ->
      let used c =
        if c.of_ <> name then None
        else
          let g : func = List.assoc name generic in
          Instance.matching ~arity:f.arity (List.map (fun a -> a.ty) args @ [ e.ty ]) (List.map (Instance.apply c.types) (g.inputs @ [ g.output ])) in
      List.filter_map used copies
    | _ -> [] in
  List.sort_uniq compare (List.concat_map about (expressions f))

(* The copies of properties come from those of functions, and not from each other. So there is an end. *)
let declarations ?(laws = false) all =
  match generic all with
  | [] -> all
  | generic ->
    let made, copies = with_copies generic [] all in
    let add copies (f : func) = List.fold_left (fun copies types -> named copies f.name types :: copies) copies (types_of generic copies f) in
    if laws then fst (with_copies generic (List.fold_left add copies (List.filter is_law (functions all))) all) else made
