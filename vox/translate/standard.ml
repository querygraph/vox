(* The type [result] of the standard library. A module that uses it gets a copy of its declaration,
   as if it were written at the top. *)
open Program

let name = "result"
let owner = "Stdlib"
let nowhere : span = { first = { line = 0; column = 0 }; last = { line = 0; column = 0 } }

let result name =
  let variant tag i = { variant = tag; fields = [ Param i ]; variant_span = nowhere } in
  { data_name = name; type_name = "result"; owner = Some owner; data_arity = 2; data_span = nowhere; data_public = true;
    variants = [ variant "Ok" 0; variant "Error" 1 ]; record = None }

let is_result = function Data (family, _) -> family = name | _ -> false

(* A type with this name in the module itself is another one. *)
let mentions declarations =
  let types = function
    | Function_def f -> Fragment.types f
    | Data_type d -> List.concat_map (fun v -> v.fields) d.variants in
  (not (List.exists (fun d -> d.data_name = name) (data_types declarations)))
  && List.exists (fun d -> List.exists (Fragment.exists_type is_result) (types d)) declarations

let declare declarations =
  if not (mentions declarations) then declarations
  else
    let functions = List.map (fun f -> f.name) (functions declarations) in
    let rec free name = if List.mem name functions then free (name ^ "_type") else name in
    let own = free name in
    let rename = Rename.(declaration (types (fun family -> if family = name then own else family))) in
    Data_type (result own) :: List.map rename declarations
