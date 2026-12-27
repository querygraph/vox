(* The functions of [Option] and [Result], and two of [List], written as the match that each one stands for. *)
open Frontend
open Pure_expr

let functions = [
  "Option",["is_some",1; "is_none",1; "get",1; "value",2; "map",2; "bind",2; "fold",3; "to_result",2; "to_list",1; "join",1; "equal",3; "compare",3];
  "Result",["is_ok",1; "is_error",1; "value",2; "map",2; "bind",2; "map_error",2; "fold",3; "to_option",1];
  "List",["hd",1; "tl",1]
]

let make loc ty family tag args =
  node loc ty "construct" ["family",`String family; "name",`String tag; "args",`List args]
let construct loc ty tag args =
  make loc ty (match tag with "Some" -> "option" | "::" -> "list" | _ -> "result") tag args
let truth loc b = make loc bool_type "bool" (string_of_bool b) []

let payloads loc : Reader_json.t -> Reader_json.t list = function
  | `List (`String "data" :: `String ("option" | "result" | "list") :: types) -> types
  | _ -> fail loc "expected an option, a result or a list"

(* An argument is an expression of the source, and [apply] gives a callback its argument. [ty] is
   the type of the whole call. Every argument is evaluated, so a default must be safe even if it
   isn't needed. *)
let expand ~reserve ~type_of ~read ~apply loc ty unit_name name args =
  let any ty = node loc ty "any" [] in
  let cases subject arms =
    let of_type = type_of subject in
    let family,types = match unit_name,payloads loc of_type with
      | "Option",[item] -> "option",["None",[]; "Some",[item]]
      | "Result",[ok;error] -> "result",["Ok",[ok]; "Error",[error]]
      | "List",[item] -> "list",["[]",[]; "::",[item;of_type]]
      | _ -> fail loc "unexpected argument of %s.%s" unit_name name in
    let arm (tag,parts) body =
      let case parts body =
        let pattern = node loc of_type "construct" ["family",`String family; "name",`String tag; "args",`List parts] in
        `Assoc ["pattern",pattern; "body",body] in
      match parts,body with
      | _,`Constant body -> case (List.map any parts) body
      | [ty],`Part body -> local ~ty reserve loc "part" (fun pattern x -> case [pattern] (body ty x))
      | [ty;rest],`First -> local ~ty reserve loc "part" (fun pattern x -> case [pattern; any rest] x)
      | [first;ty],`Rest -> local ~ty reserve loc "part" (fun pattern x -> case [any first; pattern] x)
      | _ -> assert false in
    node loc ty "match" ["subject",read subject; "cases",`List (List.map2 arm types arms)] in
  let default e k =
    local ~ty:(type_of e) reserve loc "default" (fun pattern x ->
      node loc ty "let" ["pattern",pattern; "value",read e; "body",k x]) in
  let same = `Part (fun _ x -> x) in
  let made family tag = `Part (fun _ x -> make loc ty family tag [x]) in
  let mapped family tag f item = `Part (fun _ x -> make loc ty family tag [apply f item [x]]) in
  let next f = `Part (fun _ x -> apply f ty [x]) in
  let nothing = `Constant (make loc ty "option" "None" []) in
  let is b = `Constant (truth loc b) in
  match unit_name,name,args with
  | "Option","is_some",[o] -> cases o [is false; is true]
  | "Option","is_none",[o] -> cases o [is true; is false]
  (* This branch must be impossible even in a worker that can report other, deliberate
     Invalid_argument outcomes. *)
  | "Option","get",[o] -> cases o [`Constant (node loc ty "empty_option" []); same]
  | "List","hd",[l] -> cases l [`Constant (node loc ty "raise" ["name",`String "Failure"]); `First]
  | "List","tl",[l] -> cases l [`Constant (node loc ty "raise" ["name",`String "Failure"]); `Rest]
  | "Option","value",[o;z] -> default z (fun z -> cases o [`Constant z; same])
  | "Option","map",[f;o] -> cases o [nothing; mapped "option" "Some" f (List.hd (payloads loc ty))]
  | "Option","join",[o] -> cases o [nothing; same]
  | "Option","equal",[f;a;b] ->
      cases a [`Constant (cases b [is true; is false]); `Part (fun _ x -> cases b [is false; `Part (fun _ y -> apply f ty [x;y])])]
  | "Option","compare",[f;a;b] ->
      let number n = `Constant (int loc "integer" ["value",`Int n]) in
      cases a [`Constant (cases b [number 0; number (-1)]); `Part (fun _ x -> cases b [number 1; `Part (fun _ y -> apply f ty [x;y])])]
  | "Option","bind",[o;f] -> cases o [nothing; next f]
  | "Option","fold",[z;f;o] -> default z (fun z -> cases o [`Constant z; next f])
  | "Option","to_result",[e;o] -> default e (fun e -> cases o [`Constant (make loc ty "result" "Error" [e]); made "result" "Ok"])
  | "Option","to_list",[o] ->
      let nil = make loc ty "list" "[]" [] in
      cases o [`Constant nil; `Part (fun _ x -> make loc ty "list" "::" [x;nil])]
  | "Result","is_ok",[r] -> cases r [is true; is false]
  | "Result","is_error",[r] -> cases r [is false; is true]
  | "Result","value",[r;z] -> default z (fun z -> cases r [same; `Constant z])
  | "Result","map",[f;r] -> cases r [mapped "result" "Ok" f (List.hd (payloads loc ty)); made "result" "Error"]
  | "Result","map_error",[f;r] -> cases r [made "result" "Ok"; mapped "result" "Error" f (List.nth (payloads loc ty) 1)]
  | "Result","bind",[r;f] -> cases r [next f; made "result" "Error"]
  | "Result","fold",[f;g;r] -> cases r [next f; next g]
  | "Result","to_option",[r] -> cases r [made "option" "Some"; nothing]
  | _ -> fail loc "supply all arguments to %s.%s" unit_name name
