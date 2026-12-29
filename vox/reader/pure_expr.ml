(* The compiler has resolved these calls to standard library functions.
   Expand only the cases with a known machine type. The downstream
   model, proof search and diagnostic all see the same primitive terms. *)
open Frontend

let node loc ty op fields : Reader_json.t =
  `Assoc (["op",`String op; "type",ty; "span",span loc] @ fields)

let scalar ty : Reader_json.t = `List [`String "data"; `String ty]

(* The value [()], or its pattern. *)
let nothing loc = node loc (scalar "unit") "construct" ["family",`String "unit"; "name",`String "unit_value"; "args",`List []]
let integer_type = scalar "int"
let bool_type = scalar "bool"
let char_type = scalar "char"
let string_type = scalar "string"
let int loc = node loc integer_type

(* The caller reserves fresh slots outside the source identifier map.
   The expression passed to the continuation is a variable. *)
let local ?(ty=integer_type) reserve loc name k =
  let slot = `Int (reserve ()) in
  let pat = node loc ty "bind" ["slot",slot; "name",`String name] in
  k pat (node loc ty "var" ["slot",slot])

let type_of : Reader_json.t -> Reader_json.t = function
  | `Assoc fields -> List.assoc "type" fields
  | _ -> invalid_arg "Pure_expr.type_of"

(* [fst] or [snd] of a pair. *)
let part reserve loc name pair =
  let whole = type_of pair in
  let first,second = match whole with `List [`String "tuple";a;b] -> a,b | _ -> fail loc "expected a pair" in
  let ty,other = if name = "fst" then first,second else second,first in
  local ~ty reserve loc name (fun wanted x ->
    let rest = node loc other "any" [] in
    let parts = if name = "fst" then [wanted;rest] else [rest;wanted] in
    node loc ty "let" ["pattern",node loc whole "tuple" ["args",`List parts]; "value",pair; "body",x])

let bind reserve loc name value k =
  local ~ty:(type_of value) reserve loc name (fun pat x ->
    int loc "let" ["pattern",pat; "value",value; "body",k x])

(* Integers are compared in the same way, because a character is its code. *)
let same_code loc a b = node loc bool_type "primitive" ["name",`String "="; "family",`String "int"; "args",`List [a;b]]

(* A string equals a constant if it has the same length and the same bytes. *)
let same_text reserve loc subject constant =
  let test op args ty = node loc ty "primitive" ["name",`String op; "args",`List args] in
  let equal = same_code loc in
  let number n = int loc "integer" ["value",`Int n] in
  let byte text i = equal (test "Iarray.get" [text;number i] char_type)
      (node loc char_type "integer" ["value",`Int (Char.code constant.[i])]) in
  local ~ty:string_type reserve loc "text" (fun pat text ->
    let same = List.fold_left (fun known i -> test "&&" [known;byte text i] bool_type)
        (equal (test "Iarray.length" [text] integer_type) (number (String.length constant)))
        (List.init (String.length constant) Fun.id) in
    node loc bool_type "let" ["pattern",pat; "value",subject; "body",same])

let integer reserve loc name args =
  let literal n = int loc "integer" ["value",`Int n] in
  let arithmetic op xs =
    int loc "primitive" ["name",`String op; "args",`List xs] in
  let choose op x y a b =
    let test = node loc bool_type "primitive"
        ["name",`String op; "family",`String "int"; "args",`List [x;y]] in
    int loc "if" ["args",`List [test;a;b]] in
  let bind = bind reserve loc in
  match name,args with
  | "to_int",[b] -> int loc "if" ["args",`List [b;literal 1;literal 0]]
  | "succ",[x] -> arithmetic "+" [x;literal 1]
  | "pred",[x] -> arithmetic "-" [x;literal 1]
  | "abs",[value] ->
      bind "value" value (fun x -> choose ">=" x (literal 0) x (arithmetic "~-" [x]))
  | ("min" | "max"),[a;b] ->
      let op = if name = "min" then "<=" else ">=" in
      bind "left" a (fun x -> bind "right" b (fun y -> choose op x y x y))
  | "compare",[a;b] ->
      bind "left" a (fun x -> bind "right" b (fun y ->
        choose "<" x y (literal (-1)) (choose "=" x y (literal 0) (literal 1))))
  (* [Char.compare] subtracts one code from the other, so it can return more than 1. *)
  | "difference",[a;b] ->
      let code x = int loc "primitive" ["name",`String "Char.code"; "args",`List [x]] in
      arithmetic "-" [code a;code b]
  | _ -> fail loc "unknown integer helper %s" name

(* A function of [Char] that makes a character. In a proof that is its code, between 0 and 255. *)
let character reserve loc name arg =
  let code n = int loc "integer" ["value",`Int n] in
  let primitive ty name ?(more=[]) args = node loc ty "primitive" (["name",`String name; "args",`List args] @ more) in
  let between low x high =
    let at_most a b = primitive bool_type "<=" ~more:["family",`String "int"] [a;b] in
    primitive bool_type "&&" [at_most (code low) x;at_most x (code high)] in
  let choose test yes no = node loc char_type "if" ["args",`List [test;yes;no]] in
  let chr n = primitive char_type "Char.chr" [n] in
  local ~ty:(type_of arg) reserve loc "arg" (fun pattern x ->
    let shift (first,last) op =
      let n = primitive integer_type "Char.code" [x] in
      choose (between (Char.code first) n (Char.code last)) (chr (primitive integer_type op [n;code 32])) x in
    let body = match name with
      | "chr" -> choose (between 0 x 255) (chr x) (node loc char_type "raise" ["name",`String "Invalid_argument"])
      | "lowercase_ascii" -> shift ('A','Z') "+"
      | "uppercase_ascii" -> shift ('a','z') "-"
      | _ -> fail loc "unknown function Char.%s" name in
    node loc char_type "let" ["pattern",pattern; "value",arg; "body",body])

(* {1 Division and bits with a constant}

   Integers have two's complement, so these are divisions by a power of two that round down. *)
let bits = ["land"; "lsl"; "asr"]

let power n = if n >= 0 && n < Sys.int_size - 2 then Some (1 lsl n) else None
let mask = function Some n when n > 0 && n land (n + 1) = 0 && n < max_int -> Some n | _ -> None

let special name left right =
  match name,left,right with
  | ("/" | "mod"),_,Some n -> n < 0 && n > min_int
  | "land",_,_ -> mask left <> None || mask right <> None
  | ("lsl" | "asr"),_,Some n -> power n <> None
  | _ -> false

let with_constant reserve loc name a b left right =
  let literal n = int loc "integer" ["value",`Int n] in
  let arithmetic op a b = int loc "primitive" ["name",`String op; "args",`List [a;b]] in
  (* The remainder, and what to do if it is negative. *)
  let down x n answer negative =
    bind reserve loc "part" (arithmetic "mod" x (literal n)) (fun r ->
      let test = node loc bool_type "primitive" ["name",`String "<"; "family",`String "int"; "args",`List [r;literal 0]] in
      int loc "if" ["args",`List [test;negative r;answer r]]) in
  match name,left,right with
  | "mod",_,Some n -> arithmetic "mod" a (literal (-n))
  | "/",_,Some n -> int loc "primitive" ["name",`String "~-"; "args",`List [arithmetic "/" a (literal (-n))]]
  | "land",_,_ ->
      let x,n = match mask right with Some n -> a,n | None -> b,Option.get (mask left) in
      down x (n + 1) Fun.id (fun r -> arithmetic "+" r (literal (n + 1)))
  | "lsl",_,Some n -> arithmetic "*" a (literal (1 lsl n))
  | "asr",_,Some n ->
      bind reserve loc "value" a (fun x ->
        let quotient = arithmetic "/" x (literal (1 lsl n)) in
        down x (1 lsl n) (fun _ -> quotient) (fun _ -> arithmetic "-" quotient (literal 1)))
  | _ -> invalid_arg "Pure_expr.with_constant"
