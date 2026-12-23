(* Names for values and proofs that the rest of a proof can use.

   Each step adds a name in front of what follows. What follows is written last, so a name that
   it doesn't use can be left out. *)

type t = {
  goal : Goal.t;
  fresh : unit -> string;
  mutable path : Path.t;  (* What is known after the steps so far. *)
  mutable steps : (string -> string) list;  (* The latest first. *)
}

let start goal fresh path = { goal; fresh; path; steps = [] }

(* Write the rest of the proof, then the steps before it. *)
let finish t follow = List.fold_left (fun body step -> step body) (follow t.path) t.steps

let step t write = t.steps <- write :: t.steps
let extend t facts = t.path <- Path.extend t.path facts
let prove t a b = Goal.prove t.goal t.path.order a b
let atom t = Term.atom (t.fresh ())
let lambda name body = Printf.sprintf "(λ %s. %s)" name body

let define t (x : Term.t) value =
  step t (fun body ->
    if Text.contains x.base body then Printf.sprintf "(let %s = %s in %s)" x.base (Term.show value) body else body)

(* Give the proof of a fact a name, so that later proofs don't copy it. *)
let remember t (fact : Order.fact) name =
  step t (fun body ->
    if not (Text.contains name body) then body
    else Text.app "Machine.remember" [ Term.show fact.left; Term.show fact.right; fact.proof; lambda name body ])

let learn t (facts : Order.fact list) =
  let named = List.map (fun fact -> fact, t.fresh ()) facts in
  extend t (List.map (fun ((fact : Order.fact), proof) -> { fact with proof }) named);
  List.iter (fun (fact, name) -> remember t fact name) named

(* Two equal terms, each at most the other. *)
let equal a b proof : Order.fact list =
  [ { left = a; right = b; proof = Text.app "Machine.via" [ proof ] };
    { left = b; right = a; proof = Text.app "Machine.reverse" [ proof ] } ]

(* A number that a bound mentions, with its value for the arithmetic search. *)
let number t n =
  let limit = Digits.literal n in
  if Z.gt (Z.abs n) Z.one then Goal.anchor t.goal limit.base n;
  limit

(* Give a computed value a name, with the bounds that later steps will want. [checked] proves
   that it fits in a machine integer. *)
let name t ?checked z =
  let path = t.path in
  let x = atom t in
  let within = Option.map (fun proof -> t.fresh (), proof) checked in
  let facts = Option.fold ~none:[] ~some:(fun (h, _) -> Path.within Path.low x Path.high h) within in
  let bound upper =
    match Limits.endpoint path.order t.goal.anchors z ~upper with
    | None -> None
    | Some n ->
      let limit = number t n in
      (* Report a proof that is too large only if a later step uses this bound. The choice
         of facts must not depend on the budget. *)
      let proof =
        match if upper then Order.prove path.order z limit else Order.prove path.order limit z with
        | proof -> Option.map Result.ok proof
        | exception Certificate.Large n -> Some (Error n) in
      let hint proof : Order.fact * _ * _ =
        let left, right = if upper then x, limit else limit, x in
        { left; right; proof = t.fresh () ^ "h" }, proof, n in
      Option.map hint proof in
  let below = bound false in
  let above = bound true in
  let hints = List.filter_map Fun.id [ below; above ] in
  let exact = match hints with [ (_, _, a); (_, _, b) ] -> Z.equal a b | _ -> false in
  let same = Text.app "Machine.same" [ Term.show x ] in
  let spelled : Order.fact list =
    if exact then [] else [ { left = x; right = z; proof = same }; { left = z; right = x; proof = same } ] in
  extend t (facts @ List.map (fun (f, _, _) -> f) hints @ spelled);
  t.path <- { t.path with sums = (z, x) :: t.path.sums };
  let remember ((f : Order.fact), proof, _) body =
    if not (Text.contains f.proof body) then body
    else
      match proof with
      | Error n -> raise (Certificate.Large n)
      | Ok proof ->
        Text.app "Machine.remember" [ Term.show f.left; Term.show f.right; proof; lambda f.proof body ] in
  step t (fun body ->
    let body = List.fold_right remember hints body in
    let body =
      match within with
      | None -> body
      | Some (h, proof) ->
        Text.app "Linear.within" [ Target.low; Target.high; Term.show x; proof; lambda h body ] in
    Printf.sprintf "(let %s = %s in %s)" (Term.show x) (Term.show z) body);
  x

(* The same value computed again keeps its name, so that calls with it have the same arguments. *)
let name t ?checked z =
  match Path.named t.path z with
  | None -> name t ?checked z
  | Some x ->
    let within proof body = Text.app "Linear.within" [ Target.low; Target.high; Term.show x; proof; lambda (t.fresh ()) body ] in
    Option.iter (fun proof -> step t (within proof)) checked;
    x
