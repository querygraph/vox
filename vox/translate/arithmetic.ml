(* The arithmetic of the scheduler, as typed terms. The proof about it covers every input, and the
   suite also runs it. *)
module J = Yojson.Safe.Util

(* A variable is counted from the innermost binding. The place of each term is for messages. *)
type t = { place : Issue.span; it : it }

and it =
  | Literal of Z.t
  | Variable of int
  | Limit  (* Sys.max_array_length *)
  | Binary of binary * t * t
  | Either of t * t
  | Branch of t * t * t
  | Guard of t * t  (* Raise Invalid_argument if the first holds. *)
  | Bind of t * t
  | Pair of t * t

and binary = Add | Sub | Mul | Div | Minimum | Lt | Gt | Eq

let operators =
  [ "+", (Add, "int"); "-", (Sub, "int"); "*", (Mul, "int"); "/", (Div, "int"); "min", (Minimum, "int"); "<", (Lt, "bool");
    ">", (Gt, "bool"); "=", (Eq, "bool") ]

(* Check the types and the variables on every branch, also on one that never runs. *)
let rec read ~depth expected node =
  let text name json = J.to_string (J.member name json) in
  let op = text "op" node and args = J.to_list (J.member "args" node) in
  let fail () = failwith (Printf.sprintf "unsupported %s at %s" op expected) in
  if text "type" node <> expected then fail ();
  let sub ?(depth = depth) expected node = read ~depth expected node in
  let operator = Option.bind (Text.inside "Stdlib." "" op) (fun name -> List.assoc_opt name operators) in
  let it =
    match operator, op, expected, args with
    | Some (binary, result), _, _, [ a; b ] when result = expected -> let a = sub "int" a in Binary (binary, a, sub "int" b)
    | None, "literal", "int", [ (`Int _ | `Intlit _ as n) ] when Z.sign (Decode.whole n) >= 0 -> Literal (Decode.whole n)
    | None, "var", "int", [ `Int i ] when i >= 0 && i < depth -> Variable i
    | None, "Stdlib.Sys.max_array_length", "int", [] -> Limit
    | None, "Stdlib.||", "bool", [ a; b ] -> let a = sub "bool" a in Either (a, sub "bool" b)
    | None, "if", "int", [ test; a; b ] ->
      let test = sub "bool" test in
      let a = sub "int" a in
      Branch (test, a, sub "int" b)
    | None, "seq", "int", [ guard; rest ] ->
      (* The only effect is a guard that raises [Invalid_argument]. *)
      let raises failure =
        text "op" failure = "Stdlib.invalid_arg" && text "type" failure = "unit"
        && match J.to_list (J.member "args" failure) with
           | [ message ] -> text "op" message = "string" && text "type" message = "string"
           | _ -> false in
      (match text "op" guard, text "type" guard, J.to_list (J.member "args" guard) with
       | "if", "unit", [ test; failure ] when raises failure -> let test = sub "bool" test in Guard (test, sub "int" rest)
       | _ -> fail ())
    | None, "let", "int#int", [ value; body ] -> let value = sub "int" value in Bind (value, sub ~depth:(depth + 1) expected body)
    | None, "pair", "int#int", [ a; b ] -> let a = sub "int" a in Pair (a, sub "int" b)
    | _ -> fail () in
  { place = Decode.span (J.member "span" node); it }

(* [Parallel.chunks] with the grain and the length, and [Parallel.range] with the chunk as well. *)
let functions report =
  match J.to_list (J.member "definitions" report) with
  | [ a; b ] when J.member "name" a = `String "chunks" && J.member "name" b = `String "range" ->
    let arity part = List.length (J.to_list (J.member "params" part)) in
    if not (arity a = 2 && arity b = 3) then failwith "unexpected arities";
    let chunks = read ~depth:2 "int" (J.member "body" a) in
    chunks, read ~depth:3 "int#int" (J.member "body" b)
  | _ -> failwith "unexpected bindings"

(* Both provers have a type with these constructors. *)
let write ~name ~number term =
  let node head args = Text.app (name head) args in
  let rec go { it; _ } =
    match it with
    | Literal n -> node "lit" [ number n ]
    | Variable i -> node "arg" [ number (Z.of_int i) ]
    | Limit -> "(" ^ name "limit" ^ ")"
    | Binary (op, a, b) ->
      let head = match op with Add -> "add" | Sub -> "sub" | Mul -> "mul" | Div -> "div" | Minimum -> "minimum" | Lt -> "lt" | Gt -> "gt" | Eq -> "eq" in
      node head [ go a; go b ]
    | Either (a, b) -> node "either" [ go a; go b ]
    | Branch (test, a, b) -> node "branch" [ go test; go a; go b ]
    | Guard (test, rest) -> node "guard" [ go test; go rest ]
    | Bind (value, body) -> node "bind" [ go value; go body ]
    | Pair (a, b) -> node "pair" [ go a; go b ] in
  go term

let antt = write ~name:Fun.id ~number:(Digits.spell ~zero:"zero" ~suc:"suc" ~twice:"twiceNat")
let lean = write ~name:(( ^ ) ".") ~number:Z.to_string
