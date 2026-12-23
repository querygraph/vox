(* The functions of [List], written as the recursive function that each one stands for. *)
open Pure_expr

(* With the number of arguments. *)
let functions =
  ["fold_left",3; "map",2; "filter",2; "filter_map",2; "find_opt",2; "exists",2; "for_all",2; "mem",2; "rev",1; "append",2; "length",1]

let find path =
  if Path.same path (Frontend.path ["@"]) then Some ("append",2)
  else List.find_opt (fun (name,_) -> Path.same path (Frontend.path ["List";name])) functions

let construct loc ty family tag args =
  node loc ty "construct" ["family",`String family; "name",`String tag; "args",`List args]
let empty loc ty = construct loc ty "list" "[]" []
let cons loc ty x rest = construct loc ty "list" "::" [x;rest]

(* What a function keeps next to the list: an accumulator, the element to look for, or the list
   that comes last. The rest is a callback, if there is one, and the list itself. *)
type 'a parts = { callback : 'a option; kept : 'a option; list : 'a }

let parts name args = match name,args with
  | "fold_left",[f;first;list] -> {callback=Some f; kept=Some first; list}
  | "mem",[x;list] -> {callback=None; kept=Some x; list}
  | "append",[list;last] -> {callback=None; kept=Some last; list}
  | ("rev" | "length"),[list] -> {callback=None; kept=None; list}
  | _,[f;list] -> {callback=Some f; kept=None; list}
  | _ -> invalid_arg "Lists.parts"

(* Follow a list [subject]. [item] is the type of its elements and [ty] that of the answer. [again]
   calls the function itself, with what it keeps now and the rest of the list. [apply] calls the
   callback, for an answer of a type. *)
let number loc fields op = node loc integer_type op fields
let compare_ loc op a b = node loc bool_type "primitive" ["name",`String op; "family",`String "int"; "args",`List [a;b]]

let body ~reserve ~apply ~again ~same loc name ~item ~list ~ty ~kept subject =
  let truth b = construct loc bool_type "bool" (string_of_bool b) [] in
  let choose test yes no = node loc ty "if" ["args",`List [test;yes;no]] in
  let case pattern body = `Assoc ["pattern",pattern; "body",body] in
  let kept () = Option.get kept in
  let nothing = match name with
    | "fold_left" | "append" | "rev" -> kept ()
    | "exists" | "mem" -> truth false
    | "for_all" -> truth true
    | "find_opt" -> construct loc ty "option" "None" []
    | "length" -> number loc ["value",`Int 0] "integer"
    | _ -> empty loc ty in
  local ~ty:item reserve loc "item" (fun first x -> local ~ty:list reserve loc "rest" (fun others rest ->
    let step = match name with
      | "fold_left" -> again (Some (apply ty [kept ();x])) rest
      | "rev" -> again (Some (cons loc ty x (kept ()))) rest
      | "length" ->
          (* No list has [max_int] elements, because each one takes memory. *)
          bind reserve loc "count" (again None rest) (fun n ->
            choose (compare_ loc "<" n (number loc [] "max_int"))
              (number loc ["name",`String "+"; "args",`List [n; number loc ["value",`Int 1] "integer"]] "primitive") n)
      | "append" -> cons loc ty x (again (Some (kept ())) rest)
      | "mem" -> choose (same (kept ()) x) (truth true) (again (Some (kept ())) rest)
      | "map" ->
          let mapped = match ty with `List [_;_;t] -> t | _ -> invalid_arg "Lists.body" in
          cons loc ty (apply mapped [x]) (again None rest)
      | "filter" -> choose (apply bool_type [x]) (cons loc ty x (again None rest)) (again None rest)
      | "filter_map" ->
          let mapped = match ty with `List [_;_;t] -> t | _ -> invalid_arg "Lists.body" in
          let family = Pure_types.option mapped in
          local ~ty:mapped reserve loc "part" (fun part y ->
            node loc ty "match" ["subject",apply family [x]; "cases",`List
              [case (construct loc family "option" "None" []) (again None rest);
               case (construct loc family "option" "Some" [part]) (cons loc ty y (again None rest))]])
      | "find_opt" -> choose (apply bool_type [x]) (construct loc ty "option" "Some" [x]) (again None rest)
      | "exists" -> choose (apply bool_type [x]) (truth true) (again None rest)
      | "for_all" -> choose (apply bool_type [x]) (again None rest) (truth false)
      | _ -> invalid_arg "Lists.body" in
    node loc ty "match" ["subject",subject; "cases",`List
      [case (empty loc list) nothing; case (cons loc list first others) step]]))

(* What is true of every answer, for the functions where that helps a caller and is short. *)
let promises = ["find_opt"; "length"]

let promise ~reserve ~apply loc name ~ty result =
  match name,ty with
  | "find_opt",`List [_;_;item] ->
      let case pattern body = `Assoc ["pattern",pattern; "body",body] in
      local ~ty:item reserve loc "found" (fun part x ->
        node loc bool_type "match" ["subject",result; "cases",`List
          [case (construct loc ty "option" "None" []) (construct loc bool_type "bool" "true" []);
           case (construct loc ty "option" "Some" [part]) (apply bool_type [x])]])
  | "length",_ -> compare_ loc "<=" (number loc ["value",`Int 0] "integer") result
  | _ -> invalid_arg "Lists.promise"
