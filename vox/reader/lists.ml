(* The functions of [List], written as the recursive function that each one stands for. [rev] is
   [rev rest @ [x]] here, although the library collects the elements from the front. The answer
   is the same, and it is easier to prove something about it. *)
open Pure_expr

(* With the number of arguments. *)
let functions =
  ["fold_left",3; "map",2; "filter",2; "filter_map",2; "find_opt",2; "exists",2; "for_all",2; "mem",2; "rev",1; "rev_append",2; "append",2; "length",1;
   "fold_right",3; "mapi",2; "partition",2; "assoc_opt",2; "mem_assoc",2; "nth_opt",2; "concat",1; "concat_map",2;
   "sort",2; "stable_sort",2; "sort_uniq",2;
   "take",2; "drop",2; "take_while",2; "drop_while",2; "find_map",2; "split",1; "is_empty",1;
   "filteri",2; "find_index",2; "remove_assoc",2;
   "equal",3; "compare_lengths",2; "compare_length_with",2;
   "combine",2; "map2",3; "rev_map",2;
   "find",2; "assoc",2; "nth",2; "fold_left_map",3; "concat_strings",2]

(* Other names for some of them. *)
let same_as = [["@"],"append"; ["List";"flatten"],"concat"; ["List";"fast_sort"],"sort"; ["List";"find_all"],"filter"; ["String";"concat"],"concat_strings"]

(* A function that raises an exception where this other one returns [None]. *)
let partial = ["find",("find_opt","Not_found"); "assoc",("assoc_opt","Not_found"); "nth",("nth_opt","Failure")]

let find path =
  let is names = Path.same path (Frontend.path names) in
  match List.find_opt (fun (names,_) -> is names) same_as with
  | Some (_,name) -> Some (name,List.assoc name functions)
  | None -> List.find_opt (fun (name,_) -> is ["List";name]) functions

let construct loc ty family tag args =
  node loc ty "construct" ["family",`String family; "name",`String tag; "args",`List args]
let empty loc ty = construct loc ty "list" "[]" []
let cons loc ty x rest = construct loc ty "list" "::" [x;rest]

(* What a function keeps next to the list: an accumulator, the element to look for, a number of
   elements, the list that comes last, or one that it follows as well. The rest is a callback, if there is one, and the list itself. *)
type 'a parts = { callback : 'a option; kept : 'a option; list : 'a }

let parts name args = match name,args with
  | ("fold_left" | "fold_left_map"),[f;first;list] -> {callback=Some f; kept=Some first; list}
  | "fold_right",[f;list;last] -> {callback=Some f; kept=Some last; list}
  | ("equal" | "map2"),[f;list;other] -> {callback=Some f; kept=Some other; list}
  | ("nth_opt" | "nth" | "compare_length_with"),[list;n] -> {callback=None; kept=Some n; list}
  | ("concat_strings" | "mem" | "assoc_opt" | "assoc" | "mem_assoc" | "remove_assoc" | "take" | "drop"),[x;list] -> {callback=None; kept=Some x; list}
  | ("append" | "rev_append" | "compare_lengths" | "combine"),[list;last] -> {callback=None; kept=Some last; list}
  | ("rev" | "length" | "concat" | "split" | "is_empty"),[list] -> {callback=None; kept=None; list}
  | _,[f;list] -> {callback=Some f; kept=None; list}
  | _ -> invalid_arg "Lists.parts"

(* One keeps a value that the caller doesn't give: an index. This is its type and how it starts. *)
let starts loc name = match name with
  | "mapi" | "filteri" | "find_index" -> Some (integer_type,node loc integer_type "integer" ["value",`Int 0])
  | _ -> None

(* Another function that it needs: one that puts two lists together, or one that puts an element where
   it belongs in a sorted list. [insert_new] leaves out an element that is there already. *)
let helper = function
  | "rev" | "rev_map" | "concat" | "concat_map" -> Some "append"
  | "sort" | "stable_sort" -> Some "insert"
  | "sort_uniq" -> Some "insert_new"
  | _ -> None

let sorts name = List.mem name ["sort"; "stable_sort"; "sort_uniq"]

(* Does the function only pass its arguments on, without a start, a test or a helper of its own? *)
let direct name = not (List.mem name ["mapi"; "filteri"; "find_index"; "nth_opt"; "combine"; "map2"]) && helper name = None && not (List.mem_assoc name partial)

(* Follow a list [subject]. [item] is the type of its elements and [ty] that of the answer. [again]
   calls the function itself, with what it keeps now and the rest of the list. [apply] calls the
   callback, for an answer of a type. [join] calls the [helper].

   Sorting puts each element in front of the sorted rest, and before those that are equal to it, as
   [List.stable_sort] does. For [insert], [apply] says whether the first argument may be in front. *)
let number loc fields op = node loc integer_type op fields
let compare_ loc op a b = node loc bool_type "primitive" ["name",`String op; "family",`String "int"; "args",`List [a;b]]

let text loc codes = node loc string_type "text" ["codes",`List codes]

let body ~reserve ~apply ~again ~same ~join loc name ~item ~list ~ty ~kept subject =
  let truth b = construct loc bool_type "bool" (string_of_bool b) [] in
  let choose test yes no = node loc ty "if" ["args",`List [test;yes;no]] in
  let case pattern body = `Assoc ["pattern",pattern; "body",body] in
  let kept () = Option.get kept in
  let constant n = number loc ["value",`Int n] "integer" in
  (* The two forms of a second list. *)
  let other nil more =
    let second = type_of (kept ()) in
    let element = match second with `List [_;_;t] -> t | _ -> invalid_arg "Lists.body" in
    local ~ty:element reserve loc "other" (fun first y -> local ~ty:second reserve loc "others" (fun others ys ->
      node loc ty "match" ["subject",kept (); "cases",`List
        [case (empty loc second) nil; case (cons loc second first others) (more y ys)]])) in
  let nothing = match name with
    | "equal" -> other (truth true) (fun _ _ -> truth false)
    | "compare_lengths" -> other (constant 0) (fun _ _ -> constant (-1))
    | "compare_length_with" ->
        choose (compare_ loc "=" (kept ()) (constant 0)) (constant 0)
          (choose (compare_ loc "<" (constant 0) (kept ())) (constant (-1)) (constant 1))
    | "fold_left" | "fold_right" | "append" | "rev_append" -> kept ()
    | "exists" | "mem" | "mem_assoc" -> truth false
    | "for_all" | "is_empty" -> truth true
    | "find_opt" | "find_map" | "find_index" | "assoc_opt" | "nth_opt" -> construct loc ty "option" "None" []
    | "concat_strings" -> text loc []
    | "fold_left_map" ->
        (match ty with
        | `List [_;_;mapped] -> node loc ty "tuple" ["args",`List [kept ();empty loc mapped]]
        | _ -> invalid_arg "Lists.body")
    | "partition" | "split" ->
        (match ty with
        | `List [_;a;b] -> node loc ty "tuple" ["args",`List [empty loc a;empty loc b]]
        | _ -> invalid_arg "Lists.body")
    | "length" -> number loc ["value",`Int 0] "integer"
    | "insert" | "insert_new" -> cons loc ty (kept ()) (empty loc ty)
    | _ -> empty loc ty in
  let arithmetic op n = number loc ["name",`String op; "args",`List [n;constant 1]] "primitive" in
  (* No list has [max_int] elements, because each one takes memory. *)
  let next n = node loc integer_type "if" ["args",`List [compare_ loc "<" n (number loc [] "max_int"); arithmetic "+" n; n]] in
  let none_left () = compare_ loc "<=" (kept ()) (constant 0) in
  let fewer () = Some (arithmetic "-" (kept ())) in
  let types = function `List [_;a;b] -> a,b | _ -> invalid_arg "Lists.body" in
  let pair ty a b = node loc ty "tuple" ["args",`List [a;b]] in
  (* Take a pair apart, and say what follows from its parts. *)
  let parts names pair_ty subject body =
    let a,b = types pair_ty in
    local ~ty:a reserve loc (fst names) (fun p x -> local ~ty:b reserve loc (snd names) (fun q y ->
      node loc ty "match" ["subject",subject; "cases",`List [case (pair pair_ty p q) (body x y)]])) in
  local ~ty:item reserve loc "item" (fun first x -> local ~ty:list reserve loc "rest" (fun others rest ->
    let whole = cons loc list x rest in
    let step = match name with
      | "fold_left" -> again (Some (apply ty [kept ();x])) rest
      | "fold_left_map" ->
          let state,all = types ty in
          let mapped = match all with `List [_;_;t] -> t | _ -> invalid_arg "Lists.body" in
          let one = `List [`String "tuple";state;mapped] in
          parts ("state","mapped") one (apply one [kept ();x]) (fun state y ->
            parts ("last","others") ty (again (Some state) rest) (fun last ys -> pair ty last (cons loc all y ys)))
      | "concat_strings" ->
          let string op args = node loc ty "primitive" ["name",`String op; "args",`List args] in
          let any = local ~ty:item reserve loc "next" (fun p _ -> local ~ty:list reserve loc "more" (fun q _ -> cons loc list p q)) in
          node loc ty "match" ["subject",rest; "cases",`List
            [case (empty loc list) x; case any (string "^" [x;string "^" [kept ();again (Some (kept ())) rest]])]]
      | "rev" -> join (again None rest) (cons loc ty x (empty loc ty))
      | "rev_map" ->
          let mapped = match ty with `List [_;_;t] -> t | _ -> invalid_arg "Lists.body" in
          join (again None rest) (cons loc ty (apply mapped [x]) (empty loc ty))
      | "concat" | "sort" | "stable_sort" | "sort_uniq" -> join x (again None rest)
      | "concat_map" -> join (apply ty [x]) (again None rest)
      | "rev_append" -> again (Some (cons loc ty x (kept ()))) rest
      | "length" -> bind reserve loc "count" (again None rest) next
      | "fold_right" -> apply ty [x;again (Some (kept ())) rest]
      | "mapi" ->
          let mapped = match ty with `List [_;_;t] -> t | _ -> invalid_arg "Lists.body" in
          cons loc ty (apply mapped [kept ();x]) (again (Some (next (kept ()))) rest)
      | "filteri" ->
          let others = again (Some (next (kept ()))) rest in
          choose (apply bool_type [kept ();x]) (cons loc ty x others) others
      | "find_index" ->
          choose (apply bool_type [x]) (construct loc ty "option" "Some" [kept ()]) (again (Some (next (kept ()))) rest)
      | "nth_opt" ->
          choose (none_left ()) (construct loc ty "option" "Some" [x]) (again (fewer ()) rest)
      | "equal" -> other (truth false) (fun y ys -> choose (apply bool_type [x;y]) (again (Some ys) rest) (truth false))
      | "compare_lengths" -> other (constant 1) (fun _ ys -> again (Some ys) rest)
      | "compare_length_with" -> choose (none_left ()) (constant 1) (again (fewer ()) rest)
      (* The call has compared the lengths already. *)
      | "combine" | "map2" ->
          let result = match ty with `List [_;_;t] -> t | _ -> invalid_arg "Lists.body" in
          let made y = if name = "map2" then apply result [x;y] else node loc result "tuple" ["args",`List [x;y]] in
          other (empty loc ty) (fun y ys -> cons loc ty (made y) (again (Some ys) rest))
      | "take" -> choose (none_left ()) (empty loc ty) (cons loc ty x (again (fewer ()) rest))
      | "drop" -> choose (none_left ()) whole (again (fewer ()) rest)
      | "take_while" -> choose (apply bool_type [x]) (cons loc ty x (again None rest)) (empty loc ty)
      | "drop_while" -> choose (apply bool_type [x]) (again None rest) whole
      | "is_empty" -> truth false
      | "split" ->
          let left,right = types ty in
          parts ("left","right") item x (fun a b -> parts ("lefts","rights") ty (again None rest) (fun xs ys ->
            pair ty (cons loc left a xs) (cons loc right b ys)))
      | "assoc_opt" | "mem_assoc" | "remove_assoc" ->
          let key,value = match item with `List [_;key;value] -> key,value | _ -> invalid_arg "Lists.body" in
          local ~ty:key reserve loc "key" (fun first k -> local ~ty:value reserve loc "value" (fun second v ->
            let other = again (Some (kept ())) rest in
            let found,other = match name with
              | "mem_assoc" -> truth true,other
              | "assoc_opt" -> construct loc ty "option" "Some" [v],other
              | _ -> rest,cons loc ty (node loc item "tuple" ["args",`List [k;v]]) other in
            node loc ty "match" ["subject",x; "cases",`List
              [case (node loc item "tuple" ["args",`List [first;second]]) (choose (same k (kept ())) found other)]]))
      | "partition" ->
          local ~ty:list reserve loc "yes" (fun first yes -> local ~ty:list reserve loc "no" (fun second no ->
            let both a b = node loc ty "tuple" ["args",`List [a;b]] in
            node loc ty "match" ["subject",again None rest; "cases",`List
              [case (node loc ty "tuple" ["args",`List [first;second]])
                 (choose (apply bool_type [x]) (both (cons loc list x yes) no) (both yes (cons loc list x no)))]]))
      | "append" -> cons loc ty x (again (Some (kept ())) rest)
      | "insert" | "insert_new" ->
          let in_front a b = apply bool_type [a;b] in
          let first = cons loc ty (kept ()) whole in
          let first = if name = "insert" then first else choose (in_front x (kept ())) whole first in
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
      | "find_map" ->
          let found = match ty with `List [_;_;t] -> t | _ -> invalid_arg "Lists.body" in
          local ~ty:found reserve loc "part" (fun part y ->
            node loc ty "match" ["subject",apply ty [x]; "cases",`List
              [case (construct loc ty "option" "None" []) (again None rest);
               case (construct loc ty "option" "Some" [part]) (construct loc ty "option" "Some" [y])]])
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
