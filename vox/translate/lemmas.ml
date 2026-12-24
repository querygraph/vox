(* Use a proved property to prove another one.

   A property says that a function always returns true. So call it with the values at hand, and read
   its definition: every way through it that returns false is impossible. This also covers a
   condition, since the test of [if sorted l then ... else true] is looked up like any other call.

   A property that is proved by induction can use itself for a smaller argument. *)
open Program
open Prove

(* The body of a function that isn't recursive, for these arguments. A variable of its own means
   nothing to the caller. *)
let inlined (callee : Resolved.definition) types args body =
  let known = List.combine (List.map Resolved.slot callee.func.params) args in
  let rec go (e : Resolved.expr) =
    match e.node with
    | Var slot -> Option.value (List.assoc_opt (Some slot) known) ~default:{ e with node = Var (-1) }
    | _ -> Resolved.map go e in
  go (Resolved.instantiate types body)

(* The calls of recursive functions in a property. Their arguments say which values it is about.
   With [through], those behind a function that isn't recursive count too, as in [over 5 items]
   where [over] calls [hits]. *)
let rec within ~through (e : Resolved.expr) =
  (match e.node with
   | Call { callee; _ } when callee.func.recursive -> [ e ]
   | Call { callee = { body = Compute body; _ } as callee; args; types; library = None; _ } when through ->
     within ~through (inlined callee types args body)
   | _ -> [])
  @ List.concat_map (within ~through) (Resolved.children e)

let is_law (d : Resolved.definition) = d.func.inside <> None
let calls (d : Resolved.definition) = List.concat_map (within ~through:(not (is_law d))) (Resolved.parts d.body)

(* A law that Vox wrote is an equation, and says what its left side is. It only helps where all the
   calls of that side occur. *)
let left (d : Resolved.definition) =
  let rec first (e : Resolved.expr) =
    match e.node, Resolved.children e with
    | Choose (_, yes, _), _ -> first yes
    | _, left :: _ -> within ~through:false left
    | _, [] -> [] in
  match d.func.inside, d.body with
  | Some _, Compute e -> first e
  | _ -> []

(* Can a proof use this property? One without a recursive function says nothing new. *)
let usable (d : Resolved.definition) =
  let f = d.func in
  f.check <> None && not f.recursive && d.given = [] && d.context = [] && rule Requires f = None
  && (match d.body with Compute _ -> true | _ -> false) && calls d <> []

(* The arguments on which a property can be proved by induction: one that goes to a recursive
   function is split like it is there. If it goes to several, the one with the most cases counts. *)
let structures (d : Resolved.definition) =
  let place slot = List.find_index (fun p -> Resolved.slot p = Some slot) d.func.params in
  let structure (e : Resolved.expr) =
    match e.node with
    | Call { callee = { structure = Some structure; _ }; args; _ } ->
      (match (List.nth args structure.place).node with
       | Var slot -> Option.map (fun place -> { structure with place }) (place slot)
       | _ -> None)
    | _ -> None in
  let add found (s : Resolved.structure) =
    let same, others = List.partition (fun (other : Resolved.structure) -> other.place = s.place) found in
    match same with
    | [ other ] when List.compare_lengths other.cases s.cases >= 0 -> found
    | _ -> others @ [ s ] in
  List.fold_left add [] (List.filter_map structure (calls d))

(* The same with one more level: each part of the argument's own type has a case for every
   constructor too. A rule about neighbors needs to see two of them. *)
let deeper layouts ty (structure : Resolved.structure) =
  let own (shape : Resolved.shape) =
    match shape.made with
    | None -> [ shape ]
    | Some (tag, parts) ->
      let types = List.assoc tag (Option.get (Layouts.constructors layouts ty)) in
      let split (part : Resolved.shape) part_ty =
        if part.made <> None || part_ty <> ty then [ part ]
        else
          let case (tag, types) = { part with made = Some (tag, List.map (fun _ -> { Resolved.slot = None; made = None }) types) } in
          List.map case (Option.get (Layouts.constructors layouts ty)) in
      let all = List.fold_right2 (fun part ty rest -> List.concat_map (fun one -> List.map (List.cons one) rest) (split part ty)) parts types [ [] ] in
      List.map (fun parts -> { shape with made = Some (tag, parts) }) all in
  { structure with cases = List.concat_map (fun (shape, body) -> List.map (fun shape -> shape, body) (own shape)) structure.cases }

(* The parts of an argument that has a case of its own. A proof can use itself for them. *)
let smaller layouts ty value =
  let rec parts part (value : Path.value) =
    match value with
    | Made (tag, values) ->
      let types = List.assoc tag (Option.get (Layouts.constructors layouts part)) in
      List.concat (List.map2 (fun part value -> (if part = ty then [ value ] else []) @ parts part value) types values)
    | _ -> [] in
  parts ty value

(* All ways to choose the inputs of a property so that its calls are among those on this path, and
   how many of them are. *)
let instances t (d : Resolved.definition) (path : Path.t) =
  let same ty a b = spell t ty a = spell t ty b in
  let types = List.combine (List.map Resolved.slot d.func.params) d.func.inputs in
  let rec fit (e : Resolved.expr) value known =
    match e.node with
    | Var slot when List.mem_assoc (Some slot) types ->
      (match List.assoc_opt slot known with
       | None -> [ (slot, value) :: known ]
       | Some other -> if same (List.assoc (Some slot) types) other value then [ known ] else [])
    | Call { callee; _ } when callee.func.recursive ->
      List.filter_map (fun (found, known) -> if same callee.func.output found.Path.value value then Some known else None) (answers e known)
    | Make (tag, parts) ->
      (match value with
       | Made (other, values) -> if other = tag then all parts values known else []
       | Unknown { text; _ } ->
         (match List.assoc_opt text path.tags with
          | Some (other, values, _) when other = tag -> all parts values known
          | _ -> [])
       | _ -> [ known ])
    (* Any other expression may have this value. The proof finds out. *)
    | _ -> [ known ]
  and all parts values known = List.fold_left2 (fun all part value -> List.concat_map (fit part value) all) [ known ] parts values
  and answers e known =
    match e.node with
    | Call { callee; args; types; _ } ->
      let from ((call : Path.call), (answer : Path.answer)) =
        if call.promise.unit_name <> "" || call.promise.promised <> callee.func.name || call.types <> types then []
        else
          List.map (fun known -> answer, known) (all args answer.inputs known) in
      List.concat_map from path.answers
    | _ -> [] in
  let needed = left d in
  let extend all e =
    let more (matched, known) =
      List.map (fun ((answer : Path.answer), known) -> (if List.mem answer.given matched then matched else answer.given :: matched), known) (answers e known) in
    List.concat_map (fun one -> if List.memq e needed then more one else more one @ [ one ]) all in
  (* One that covers many calls says more about them. *)
  List.fold_left extend [ [], [] ] (calls d)
  |> List.stable_sort (fun (a, _) (b, _) -> List.compare_lengths b a)
  |> List.map (fun (matched, known) -> List.length matched, known)

(* The arguments for a property, best ones first, and how many calls they cover. [itself] has the place of the induction. *)
let arguments t s (d : Resolved.definition) ?itself path =
  let slots = List.map Resolved.slot d.func.params in
  let complete known =
    let argument i slot = match Option.bind slot (fun slot -> List.assoc_opt slot known), itself with
      | Some value, _ -> Some value
      | None, Some place when i <> place -> Some (List.nth s.arguments i)
      | None, _ -> None in
    List.mapi argument slots in
  let choices (matched, known) =
    let values = complete known in
    List.map (fun values -> matched, values) @@
    match itself with
    | None -> [ values ]
    | Some place ->
      let ty = List.nth d.func.inputs place in
      let ends = smaller t.layouts ty (List.nth s.arguments place) in
      let allowed = match List.nth values place with
        | Some value -> List.filter (fun other -> spell t ty other = spell t ty value) ends
        | None -> ends in
      List.map (fun value -> List.mapi (fun i other -> if i = place then Some value else other) values) allowed in
  let all = List.concat_map choices (instances t d path) in
  List.filter_map (fun (matched, values) -> if List.mem None values then None else Some (matched, List.map Option.get values)) all

(* How many properties one step of a proof may use, and how many laws that Vox wrote. These come to
   an end by themselves. *)
let most = 8
let most_laws = 32

(* Show that a test succeeds, with the help of the properties before this one. Each use makes new
   calls, which could be used forever, as in [l @ []] and then [(l @ []) @ []]. So what was possible
   before the last use comes first. [waiting] has that, in order. Of the new uses, one that is about
   more of the calls here comes first. Vox's own laws come before all others, because they make a
   value simpler. *)
let truth t s ~at reason value path accept =
  (* A law that Vox wrote is only for the functions in it. Its own proof only uses other laws, as
     when Vox found it. *)
  let here = lazy (List.map (fun (f : func) -> f.name) (Samples.reach (List.map (fun (_, (d : Resolved.definition)) -> d.func) t.functions) [ s.goal.func.name ])) in
  let helps ((d : Resolved.definition), _) =
    let known (e : Resolved.expr) = match e.node with Call { callee; _ } -> List.mem callee.func.name (Lazy.force here) | _ -> true in
    if not (is_law d) then s.goal.func.inside = None else List.for_all known (calls d) in
  let rec attempt used waiting path =
    truth t s ~missing:(fun () -> help used waiting path) ~at reason value path accept
  and help used waiting path =
    let candidate (d : Resolved.definition) ?itself goal =
      if d.func.arity > 0 && d.func.arity <> s.goal.func.arity then [] else
      let fresh_ (matched, args) =
        let key = d.func.name, List.map2 (spell t) d.func.inputs args in
        if List.mem_assoc key used then None else Some (matched, (key, (d, goal, args))) in
      List.filter_map fresh_ (arguments t s d ?itself path) in
    let own = match t.induction with
      | Some (d, place, goal) -> candidate d ~itself:place goal
      | None -> [] in
    let rec first = function
      | [] -> raise (Unproved (Explain.place at))
      | (key, (d, goal, args)) :: rest ->
        let cases = t.cases and reached = ref false in
        let follow path = reached := true; attempt ((key, is_law d) :: used) rest path in
        (* More facts can't hurt, so go back only if this property says nothing here. *)
        try suppose t s ~at d goal args path follow with
        | (Unproved _ | Unbounded _ | Certificate.Large _ | Issue.Found { code = "V302"; _ }) when not !reached ->
          t.cases <- cases;
          first rest in
    let laws, properties = List.partition snd used in
    if List.length properties >= most || List.length laws >= most_laws then raise (Unproved (Explain.place at))
    else
      let sorted lemmas =
        List.concat_map (fun (d, goal) -> candidate d goal) lemmas |> List.stable_sort (fun (a, _) (b, _) -> compare b a) in
      let found = List.map snd (own @ sorted (List.filter helps t.lemmas)) in
      let add all (key, use) = if List.mem_assoc key all then all else (key, use) :: all in
      let laws, others = List.partition (fun (_, (d, _, _)) -> is_law d) (List.rev (List.fold_left add (List.rev waiting) found)) in
      first (laws @ others) in
  if t.lemmas = [] && t.induction = None then Prove.truth t s ~at reason value path accept
  else
    let cases = t.cases and quiet = t.quiet in
    let missing () =
      match
        t.quiet <- true;
        Fun.protect ~finally:(fun () -> t.quiet <- quiet) (fun () -> help [] [] path)
      with
      | proof -> proof
      | exception (Unproved _ | Unbounded _ | Certificate.Large _ | Issue.Found { code = "V302"; _ }) ->
        t.cases <- cases;
        fail t s ~at path reason in
    Prove.truth t s ~missing ~at reason value path accept
