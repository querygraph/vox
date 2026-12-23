(* OxCaml keeps types and functions apart, and AnTT gives them one namespace. Give a type that
   shares its name with a function another name in the proof. Do it in the whole report, so that
   a library and its callers agree. *)
open Program

(* The new names of the types that need one, and none for a type that keeps its own. *)
let shared declarations =
  let functions = List.map (fun f -> f.name) (functions declarations) and types = data_types declarations in
  let tags = List.concat_map (fun d -> List.map (fun v -> v.variant) d.variants) types in
  let taken = functions @ tags @ List.map (fun d -> d.data_name) types in
  let rec free name = if List.mem name taken then free (name ^ "_type") else name in
  let rename d = if List.mem d.data_name functions then Some (d.data_name, free d.data_name) else None in
  List.filter_map rename types
