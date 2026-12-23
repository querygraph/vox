(* A match on integers, characters or strings, as a chain of tests. The compiler has shown that
   the cases cover every value, so the last one needs no test. *)
open Typedtree
open Frontend
open Pure_expr

type constant = Code of int | Text of string

let rec constants (p : pattern) =
  match p.pat_desc with
  | Tpat_constant (Const_int n) -> [Code n]
  | Tpat_constant (Const_char c) -> [Code (Char.code c)]
  | Tpat_constant (Const_string (s,_,_)) -> [Text s]
  | Tpat_or (a,b,None) -> constants a @ constants b
  | _ -> fail p.pat_loc "expected constants, a variable or a wildcard"

let rec tested (p : pattern) =
  match p.pat_desc with
  | Tpat_constant _ -> true
  | Tpat_or (a,b,_) -> tested a || tested b
  | Tpat_alias {pattern;_} -> tested pattern
  | _ -> false

(* The patterns that a pattern stands for, with no constant inside an alternative. *)
let rec alternatives (p : pattern) =
  let some inside build = List.map (fun d -> { p with pat_desc = build d }) inside in
  let rec each = function
    | [] -> [[]]
    | first :: rest -> let rest = each rest in List.concat_map (fun a -> List.map (List.cons a) rest) first in
  if tested p then [p]
  else match p.pat_desc with
    | Tpat_or (a,b,_) ->
        (match alternatives a, alternatives b with
         | [_],[_] when not (inside a || inside b) -> [p]
         | a,b -> a @ b)
    | Tpat_alias a -> some (alternatives a.pattern) (fun pattern -> Tpat_alias { a with pattern })
    | Tpat_tuple parts ->
        some (each (List.map (fun (l,p) -> List.map (fun p -> l,p) (alternatives p)) parts)) (fun parts -> Tpat_tuple parts)
    | Tpat_construct (l,d,m,parts,None) ->
        some (each (List.map (fun (s,p) -> List.map (fun p -> s,p) (alternatives p)) parts))
          (fun parts -> Tpat_construct (l,d,m,parts,None))
    | Tpat_record (fields,r,closed) ->
        some (each (List.map (fun (l,d,p) -> List.map (fun p -> l,d,p) (alternatives p)) fields))
          (fun fields -> Tpat_record (fields,r,closed))
    | _ -> [p]

(* Does it have a constant anywhere? *)
and inside (p : pattern) =
  let found = ref false in
  let visit (type k) (p : k general_pattern) = match p.pat_desc with Tpat_constant _ -> found := true | _ -> () in
  iter_general_pattern { f = visit } p;
  !found

(* An interval of characters arrives as all of its members. *)
let ranges codes =
  let add found n = match found with
    | (first,last) :: rest when n = last + 1 -> (first,n) :: rest
    | _ -> (n,n) :: found in
  List.rev (List.fold_left add [] (List.sort_uniq compare codes))

let test reserve loc ty subject constants =
  let both name args = node loc bool_type "primitive" ["name",`String name; "args",`List args] in
  let compare op n =
    let n = node loc ty "integer" ["value",`Int n] in
    node loc bool_type "primitive" ["name",`String op; "family",`String "int"; "args",`List [subject;n]] in
  let within (first,last) =
    if first = last then compare "=" first else both "&&" [compare ">=" first;compare "<=" last] in
  let codes = List.filter_map (function Code n -> Some n | Text _ -> None) constants in
  let texts = List.filter_map (function Text s -> Some s | Code _ -> None) constants in
  let tests = List.map within (ranges codes) @ List.map (same_text reserve loc subject) texts in
  List.fold_left (fun a b -> both "||" [a;b]) (List.hd tests) (List.tl tests)

(* [name] binds a variable of the source, [read] reads a guard and [last] the answer of a case. *)
let chain ~reserve ~name ~read ~last loc ty result subject cases =
  let rec go = function
    | [] -> fail loc "expected an exhaustive match"
    | (p,guard,rhs) :: rest ->
        let choose tests =
          if rest = [] && guard = None then last rhs
          else match tests @ Option.to_list (Option.map read guard) with
            | [] -> last rhs
            | first :: others ->
                let test = List.fold_left (fun a b ->
                  node loc bool_type "primitive" ["name",`String "&&"; "args",`List [a;b]]) first others in
                let yes = last rhs in
                node loc result "if" ["args",`List [test;yes;go rest]] in
        let rec take (p : pattern) = match p.pat_desc with
          | Tpat_any -> choose []
          | Tpat_var _ -> bound p (fun () -> choose [])
          | Tpat_alias {pattern;_} -> bound p (fun () -> take pattern)
          | _ -> choose [test reserve p.pat_loc ty subject (constants p)]
        and bound p body =
          let pattern = name p in
          node loc result "let" ["pattern",pattern; "value",subject; "body",body ()] in
        take p in
  go cases
