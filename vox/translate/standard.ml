(* The types [result] and [unit] of the standard library. A module that uses one gets a copy of its
   declaration, as if it were written at the top. *)
open Program

let owner = "Stdlib"
let nowhere : span = { first = { line = 0; column = 0 }; last = { line = 0; column = 0 } }

(* No name in AnTT can be written as [()]. A constructor of a program starts with a capital letter. *)
let nothing = "unit_value"
let written tag = if tag = nothing then "()" else tag

let types =
  let variant (tag, fields) = { variant = tag; fields; variant_span = nowhere } in
  let declare name arity variants =
    { data_name = name; type_name = name; owner = Some owner; data_arity = arity; data_span = nowhere; data_public = true;
      variants = List.map variant variants; record = None } in
  [ declare "result" 2 [ "Ok", [ Param 0 ]; "Error", [ Param 1 ] ]; declare "unit" 0 [ nothing, [] ] ]

(* Those that the declarations use. A type with the same name in the module itself is another one. *)
let used declarations =
  let types_in = function
    | Function_def f -> Fragment.types f
    | Data_type d -> List.concat_map (fun v -> v.fields) d.variants in
  let mentions d =
    let is = function Data (family, _) -> family = d.data_name | _ -> false in
    (not (List.exists (fun own -> own.data_name = d.data_name) (data_types declarations)))
    && List.exists (fun declaration -> List.exists (Fragment.exists_type is) (types_in declaration)) declarations in
  List.filter mentions types

let mentions declarations = used declarations <> []

let declare declarations =
  let functions = List.map (fun f -> f.name) (functions declarations) in
  let rec free name = if List.mem name functions then free (name ^ "_type") else name in
  let add declarations d =
    let own = free d.data_name in
    let rename = Rename.(declaration (types (fun family -> if family = d.data_name then own else family))) in
    Data_type { d with data_name = own } :: List.map rename declarations in
  List.fold_left add declarations (used declarations)
