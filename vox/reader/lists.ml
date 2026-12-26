(* The functions of [List], written as the recursive function that each one stands for. [rev] is
   [rev rest @ [x]] here, although the library collects the elements from the front. The answer
   is the same, and it is easier to prove something about it. *)
open Pure_expr

(* With the number of arguments. *)
let functions =
  ["fold_left",3; "map",2; "filter",2; "filter_map",2; "find_opt",2; "exists",2; "for_all",2; "mem",2; "rev",1; "rev_append",2; "append",2; "length",1;
   "fold_right",3; "mapi",2; "partition",2; "assoc_opt",2; "mem_assoc",2; "nth_opt",2; "concat",1; "concat_map",2;
   "sort",2; "stable_sort",2; "sort_uniq",2]

(* Other names for some of them. *)
let same_as = [["@"],"append"; ["List";"flatten"],"concat"; ["List";"fast_sort"],"sort"]

let find path =
  let is names = Path.same path (Frontend.path names) in
  match List.find_opt (fun (names,_) -> is names) same_as with
  | Some (_,name) -> Some (name,List.assoc name functions)
  | None -> List.find_opt (fun (name,_) -> is ["List";name]) functions

let construct loc ty family tag args =
  node loc ty "construct" ["family",`String family; "name",`String tag; "args",`List args]
let empty loc ty = construct loc ty "list" "[]" []
let cons loc ty x rest = construct loc ty "list" "::" [x;rest]

(* What a function keeps next to the list: an accumulator, the element to look for, or the list
   that comes last. The rest is a callback, if there is one, and the list itself. *)
type 'a parts = { callback : 'a option; kept : 'a option; list : 'a }

let parts name args = match name,args with
  | "fold_left",[f;first;list] -> {callback=Some f; kept=Some first; list}
  | "fold_right",[f;list;last] -> {callback=Some f; kept=Some last; list}
  | "nth_opt",[list;n] -> {callback=None; kept=Some n; list}
  | ("mem" | "assoc_opt" | "mem_assoc"),[x;list] -> {callback=None; kept=Some x; list}
  | ("append" | "rev_append"),[list;last] -> {callback=None; kept=Some last; list}
  | ("rev" | "length" | "concat"),[list] -> {callback=None; kept=None; list}
  | _,[f;list] -> {callback=Some f; kept=None; list}
  | _ -> invalid_arg "Lists.parts"

(* One keeps a value that the caller doesn't give: an index. This is its type and how it starts. *)
let starts loc name = match name with
  | "mapi" -> Some (integer_type,node loc integer_type "integer" ["value",`Int 0])
  | _ -> None

(* Another function that it needs: one that puts two lists together, or one that puts an element where
   it belongs in a sorted list. [insert_new] leaves out an element that is there already. *)
let helper = function
  | "rev" | "concat" | "concat_map" -> Some "append"
  | "sort" | "stable_sort" -> Some "insert"
  | "sort_uniq" -> Some "insert_new"
  | _ -> None

let sorts name = List.mem name ["sort"; "stable_sort"; "sort_uniq"]

(* Does the function only pass its arguments on, without a start, a test or a helper of its own? *)
let direct name = not (List.mem name ["mapi"; "nth_opt"]) && helper name = None

(* Follow a list [subject]. [item] is the type of its elements and [ty] that of the answer. [again]
   calls the function itself, with what it keeps now and the rest of the list. [apply] calls the
   callback, for an answer of a type. [join] calls the [helper].

   Sorting puts each element in front of the sorted rest, and before those that are equal to it, as
   [List.stable_sort] does. For [insert], [apply] says whether the first argument may be in front. *)
let number loc fields op = node loc integer_type op fields
let compare_ loc op a b = node loc bool_type "primitive" ["name",`String op; "family",`String "int"; "args",`List [a;b]]

let body ~reserve ~apply ~again ~same ~join loc name ~item ~list ~ty ~kept subject =
  let truth b = construct loc bool_type "bool" (string_of_bool b) [] in
  let choose test yes no = node loc ty "if" ["args",`List [test;yes;no]] in
  let case pattern body = `Assoc ["pattern",pattern; "body",body] in
  let kept () = Option.get kept in
  let nothing = match name with
    | "fold_left" | "fold_right" | "append" | "rev_append" -> kept ()
    | "exists" | "mem" | "mem_assoc" -> truth false
    | "for_all" -> truth true
    | "find_opt" | "assoc_opt" | "nth_opt" -> construct loc ty "option" "None" []
    | "partition" -> node loc ty "tuple" ["args",`List [empty loc list;empty loc list]]
    | "length" -> number loc ["value",`Int 0] "integer"
    | "insert" | "insert_new" -> cons loc ty (kept ()) (empty loc ty)
    | _ -> empty loc ty in
  let constant n = number loc ["value",`Int n] "integer" in
  let arithmetic op n = number loc ["name",`String op; "args",`List [n;constant 1]] "primitive" in
  (* No list has [max_int] elements, because each one takes memory. *)
  let next n = node loc integer_type "if" ["args",`List [compare_ loc "<" n (number loc [] "max_int"); arithmetic "+" n; n]] in
  local ~ty:item reserve loc "item" (fun first x -> local ~ty:list reserve loc "rest" (fun others rest ->
    let step = match name with
      | "fold_left" -> again (Some (apply ty [kept ();x])) rest
      | "rev" -> join (again None rest) (cons loc ty x (empty loc ty))
      | "concat" | "sort" | "stable_sort" | "sort_uniq" -> join x (again None rest)
      | "concat_map" -> join (apply ty [x]) (again None rest)
      | "rev_append" -> again (Some (cons loc ty x (kept ()))) rest
      | "length" -> bind reserve loc "count" (again None rest) next
      | "fold_right" -> apply ty [x;again (Some (kept ())) rest]
      | "mapi" ->
          let mapped = match ty with `List [_;_;t] -> t | _ -> invalid_arg "Lists.body" in
          cons loc ty (apply mapped [kept ();x]) (again (Some (next (kept ()))) rest)
      | "nth_opt" ->
          choose (compare_ loc "<=" (kept ()) (constant 0)) (construct loc ty "option" "Some" [x])
            (again (Some (arithmetic "-" (kept ()))) rest)
      | "assoc_opt" | "mem_assoc" ->
          let key,value = match item with `List [_;key;value] -> key,value | _ -> invalid_arg "Lists.body" in
          local ~ty:key reserve loc "key" (fun first k -> local ~ty:value reserve loc "value" (fun second v ->
            let found = if name = "mem_assoc" then truth true else construct loc ty "option" "Some" [v] in
            node loc ty "match" ["subject",x; "cases",`List
              [case (node loc item "tuple" ["args",`List [first;second]]) (choose (same k (kept ())) found (again (Some (kept ())) rest))]]))
      | "partition" ->
          local ~ty:list reserve loc "yes" (fun first yes -> local ~ty:list reserve loc "no" (fun second no ->
            let both a b = node loc ty "tuple" ["args",`List [a;b]] in
            node loc ty "match" ["subject",again None rest; "cases",`List
              [case (node loc ty "tuple" ["args",`List [first;second]])
                 (choose (apply bool_type [x]) (both (cons loc list x yes) no) (both yes (cons loc list x no)))]]))
      | "append" -> cons loc ty x (again (Some (kept ())) rest)
      | "insert" | "insert_new" ->
          let in_front a b = apply bool_type [a;b] in
          let there = cons loc ty x rest in
          let first = cons loc ty (kept ()) there in
          let first = if name = "insert" then first else choose (in_front x (kept ())) there first in
          choose (in_front (kept ()) x) first (cons loc ty x (again (Some (kept ())) rest))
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
