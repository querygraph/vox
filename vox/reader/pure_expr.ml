(* The compiler has resolved these calls to standard library functions.
   Expand only the cases with a known machine type. The downstream
   model, proof search and diagnostic all see the same primitive terms. *)
open Frontend

let node loc ty op fields : Reader_json.t =
  `Assoc (["op",`String op; "type",ty; "span",span loc] @ fields)

let scalar ty : Reader_json.t = `List [`String "data"; `String ty]
let integer_type = scalar "int"
let bool_type = scalar "bool"
let char_type = scalar "char"
let string_type = scalar "string"
let option_type : Reader_json.t = `List [`String "data"; `String "option"; integer_type]
let int loc = node loc integer_type

(* The caller reserves fresh slots outside the source identifier map.
   The expression passed to the continuation is a variable. *)
let local ?(ty=integer_type) reserve loc name k =
  let slot = `Int (reserve ()) in
  let pat = node loc ty "bind" ["slot",slot; "name",`String name] in
  k pat (node loc ty "var" ["slot",slot])

let bind reserve loc name value k =
  local reserve loc name (fun pat x ->
    int loc "let" ["pattern",pat; "value",value; "body",k x])

(* A string equals a constant if it has the same length and the same bytes. *)
let same_text reserve loc subject constant =
  let test op args ty = node loc ty "primitive" ["name",`String op; "args",`List args] in
  let equal a b = node loc bool_type "primitive" ["name",`String "="; "family",`String "int"; "args",`List [a;b]] in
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
  | _ -> fail loc "unknown integer helper %s" name

let option reserve loc name subject default =
  let arm tag args body =
    let pat = node loc option_type "construct"
        ["family",`String "option"; "name",`String tag; "args",`List args] in
    `Assoc ["pattern",pat; "body",body] in
  let cases ty pattern no yes =
    node loc ty "match"
      ["subject",subject; "cases",`List [arm "None" [] no; arm "Some" [pattern] yes]] in
  let extract on_none =
    local reserve loc "present" (fun pat x -> cases integer_type pat on_none x) in
  match name,default with
  | "value",Some arg ->
      (* Both arguments are strict. In particular the default must
         be safe even when a value is present. *)
      bind reserve loc "default" arg extract
  | "get",None ->
      (* This branch must be impossible even in a worker that can
         report other, deliberate Invalid_argument outcomes. *)
      extract (int loc "empty_option" [])
  | ("is_some" | "is_none"),None ->
      let tag b = node loc bool_type "construct"
          ["family",`String "bool"; "name",`String (string_of_bool b); "args",`List []] in
      cases bool_type (int loc "any" []) (tag (name = "is_none")) (tag (name = "is_some"))
  | _ -> fail loc "unexpected arguments to Option.%s" name
