(* Prove what a function claims about a returned value: that it fits, that a rule accepts it, or
   that it equals the result of a simpler function. *)
open Program
open Prove

(* A bit that wasn't tested should differ from the other one. This is only for an example. *)
let opposite path left right =
  let settle path (x, y) =
    match (x : Path.value) with
    | Opaque name when Path.bit path name = None ->
      let other = match (y : Path.value) with
        | Bit bit -> bit
        | Opaque name -> (match Path.bit path name with Some (bit, _) -> bit | None -> false)
        | _ -> invalid_arg "Claims.opposite" in
      Path.record path name (not other) ""
    | _ -> path in
  List.fold_left settle path [ left, right; right, left ]

(* The constructor of a value, with a proof. *)
let tagged t s (value : Path.value) path follow =
  match value with
  | Unknown { ty; text; fits } -> distinguish t s ~ty ~text ~fits path follow
  | Made (tag, parts) -> follow (tag, parts, "refl") path
  | _ -> invalid_arg "Claims.tagged"

let rec equal t s ~at reason (left : Path.value) (right : Path.value) (path : Path.t) =
  match left, right with
  | Made (a, []), Made (b, []) when a = b -> "refl"
  | Made ("Some", [ a ]), Made ("Some", [ b ]) -> Text.app "Reference.present" [ equal t s ~at reason a b path ]
  | Int a, Int b ->
    let first = at_most t s ~at path reason a b in
    Text.app "Machine.antisymmetric" [ first; at_most t s ~at path reason b a ]
  | _ ->
    match Path.same_bit path left right, left, right with
    | Some proof, _, _ -> proof
    | None, (Unknown _ | Made (_, [])), (Unknown _ | Made (_, [])) ->
      tagged t s left path (fun (x, xs, p) path ->
        tagged t s right path (fun (y, ys, q) path ->
          if x = y && xs = [] && ys = [] then Text.app "Reference.same" [ p; q ] else fail t s ~at path reason))
    | None, (Bit _ | Opaque _), (Bit _ | Opaque _) -> fail t s ~at (opposite path left right) reason
    | None, _, _ -> fail t s ~at path reason

(* What the same position holds in the array of a simpler function. *)
let reference t s path name value =
  let other = List.assoc name t.functions in
  match other.body with
  | Each { index; item; _ } ->
    let env = bind index (Path.Int Path.position) (parameters other.func s.arguments) in
    let agree expected path =
      leaf t s (equal t s ~at:s.body (Printf.sprintf "the result of %s at this position" name) expected value path) in
    eval t s item env path (Then agree)
  | _ -> invalid_arg "Claims.reference"

(* A proof that every integer in a value fits. The declaration of a type decides which parts of a
   value need one. [field] is the declared type of the part, with the parameters of the type
   around it. A part that is one of these parameters needs a proof only if it has integers. *)
let fitting t s ~at value path =
  let rec fit field ty (value : Path.value) =
    let bounded = Layouts.condition t.layouts ty <> None in
    match field, value with
    | Param _, _ when not bounded -> "tt"
    | _, Int x when ty = char -> interval t s ~at path Term.zero x Path.byte "a character's code"
    | _, Int x when ty = int -> fits t s ~at path x
    | _, Unknown { fits = Some proof; _ } when bounded -> proof
    | _, Buffer b ->
      let size = interval t s ~at path Term.zero (Path.length b) Path.high "the length of an array" in
      pair size (Option.value b.cells ~default:"(λ _ _. tt)")
    | _, Made (tag, values) ->
      let types = List.assoc tag (Option.get (Layouts.constructors t.layouts ty)) in
      let fields = Layouts.declared t.layouts (match field with Param _ -> None | _ -> Some field) ty tag in
      let covered = List.filter (fun (field, _, _) -> Layouts.covered t.layouts field) (List.map2 (fun f (t, v) -> f, t, v) fields (List.combine types values)) in
      (match List.map (fun (field, ty, value) -> fit field ty value) covered with
       | [] -> "tt"
       | [ proof ] -> proof
       | proofs -> Text.product proofs)
    | _, Unknown { text; _ } -> Text.app (Layouts.always field) [ Target.low; Target.high; text ]
    | _ -> "tt" in
  fit (Param 0) (Fragment.result s.goal.func) value

let returned t s value path =
  let f = s.goal.func and at = s.body in
  if f.check <> None then truth t s ~at "a true result on this path" value path (leaf t s)
  else begin
    let safe = fitting t s ~at value path in
    let promise r extra =
      let holds ok path = truth t s ~at ("postcondition " ^ r.predicate) ok path (leaf t s) in
      pair safe (enter t s (List.assoc r.predicate t.functions) (s.arguments @ extra @ [ value ]) path (Then holds)) in
    match rule Same_as f, rule Ensures_each f, rule Ensures f with
    | Some r, _, _ -> pair safe (reference t s path r.predicate value)
    | _, Some r, _ -> promise r [ Path.Int Path.position ]
    | _, _, Some r -> promise r []
    | None, None, None -> leaf t s safe
  end

(* The test of a search at one position must agree with the rule about it. *)
let tested t s search value path =
  let kind = Search.criterion search in
  match rule kind s.goal.func with
  | None -> leaf t s "tt"
  | Some r ->
    let what = if kind = First then "the first match of " else "the outcome using " in
    let compare expected path = leaf t s (equal t s ~at:s.body (what ^ r.predicate) expected value path) in
    enter t s (List.assoc r.predicate t.functions) (s.arguments @ [ Int Path.position ]) path (Then compare)
