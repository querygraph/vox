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

let rec equal t s ~at reason (left : Path.value) (right : Path.value) (path : Path.t) =
  match left, right with
  | Optional None, Optional None -> "refl"
  | Optional (Some a), Optional (Some b) -> Text.app "Reference.present" [ equal t s ~at reason a b path ]
  | Optional _, _ -> fail t s ~at path reason
  | Int a, Int b ->
    let first = at_most t s ~at path reason a b in
    Text.app "Machine.antisymmetric" [ first; at_most t s ~at path reason b a ]
  | _ ->
    match Path.same_bit path left right, left, right with
    | Some proof, _, _ -> proof
    | None, Member (family, a), Member (_, b) ->
      distinguish t s family a path (fun path ->
        distinguish t s family b path (fun path ->
          let (x, p), (y, q) = constructor path a, constructor path b in
          if x = y then Text.app "Reference.same" [ p; q ] else fail t s ~at path reason))
    | None, _, _ -> fail t s ~at (opposite path left right) reason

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

let fitting t s ~at value path =
  let f = s.goal.func in
  let fits x =
    if f.output = char then interval t s ~at path Term.zero x Path.byte "a character's code"
    else fits t s ~at path x in
  let integer : Path.value -> _ = function Int x -> Some (fits x) | _ -> None in
  match Goal.validity t.records (Fragment.element f.output), value with
  | Some _, (Path.Optional (Some x) | (Path.Int _ as x)) -> Option.value (integer x) ~default:"tt"
  | Some _, Row (_, values) ->
    (match List.filter_map integer values with [ one ] -> one | proofs -> Text.product proofs)
  | _ -> "tt"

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
