(* What a pattern asks of a value on machine integers, and the parts of it that get a name. The
   compiler checked that the cases of a match cover every value. *)
open Program

type t = {
  tests : Resolved.expr list;  (* All of them have to hold. *)
  names : (int * Resolved.expr) list;  (* The slot of each name, and the part that it means. *)
}

let anything = { tests = []; names = [] }
let ty = Resolved.ty

(* Tests in the place of the pattern [p]. *)
let boolean (x : Resolved.expr) p node : Resolved.expr =
  { node; source = { x.source with ty = bool; span = p.pattern_span } }

let both x p (a : Resolved.expr) b = boolean x p (Choose (a, b, boolean x p (Boolean false)))
let either x p (a : Resolved.expr) b = boolean x p (Choose (a, boolean x p (Boolean true), b))

let every x p = function [] -> None | first :: rest -> Some (List.fold_left (both x p) first rest)

(* [x] is a variable or a part of one, so it can be used more than once. *)
let rec read ~file layouts (x : Resolved.expr) p =
  let fail message = Issue.unsupported ~file p.pattern_span "%s" message in
  let sub = read ~file layouts in
  if p.shape <> Omitted && p.pattern_type <> ty x then fail "this pattern has a different type from its subject";
  let test node = { anything with tests = [ boolean x p node ] } in
  match p.shape with
  | Any | Omitted -> anything
  | Bind { slot; _ } -> { anything with names = [ slot, x ] }
  | Alias (a, b) -> join (sub x a) (sub x b)
  | Or (a, b) ->
    let left = sub x a and right = sub x b in
    let sorted t = List.sort (fun (a, _) (b, _) -> compare a b) t.names in
    if sorted left <> sorted right then fail "a name must mean the same part on both sides of |";
    (match every x a left.tests, every x b right.tests with
     | Some a, Some b -> { left with tests = [ either x p a b ] }
     | _ -> { left with tests = [] })
  | Case { constructor = { family = "bool"; tag }; parts = []; _ } ->
    if tag = "true" then { anything with tests = [ x ] }
    else test (Choose (x, boolean x p (Boolean false), boolean x p (Boolean true)))
  | Case { constructor; parts = []; _ } when Records.tags layouts (ty x) <> None -> test (Is { tag = constructor.tag; operand = x })
  | Case { parts; width = Some _; _ } ->
    let record = match Records.record layouts (ty x) with
      | Some record -> record
      | None -> fail "expected a record of integers, Booleans and enumerations" in
    let field index ty part =
      sub { node = Field { record; index; base = x }; source = { x.source with ty; span = part.pattern_span } } part in
    List.fold_left join anything (List.mapi (fun i (ty, part) -> field i ty part) (List.combine (Records.fields record) parts))
  | Case { constructor = { family = "option"; _ }; _ } -> fail "match on this option separately"
  | Product _ | Case _ -> fail "expected a variable, a record or a constructor of an enumeration"

and join a b = { tests = a.tests @ b.tests; names = a.names @ b.names }

(* A pattern that takes any value under one name. *)
let simple p = match p.shape with Bind _ | Any -> true | _ -> false
