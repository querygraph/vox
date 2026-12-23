(* OxCaml keeps types and functions apart, and AnTT gives them one namespace. Give a type that
   shares its name with a function another name in the proof. Do it in the whole report, so that
   a library and its callers agree. *)
open Program

let rec ty change = function
  | Param _ | Capability _ as t -> t
  | Data (name, args) -> Data (change name, List.map (ty change) args)
  | Arrow parts -> Arrow (List.map (ty change) parts)
  | Tuple parts -> Tuple (List.map (ty change) parts)

let constructor change (c : constructor) = { c with family = change c.family }

let rec pattern change p =
  let sub = pattern change in
  let shape =
    match p.shape with
    | (Any | Omitted | Bind _) as s -> s
    | Alias (a, b) -> Alias (sub a, sub b)
    | Or (a, b) -> Or (sub a, sub b)
    | Product parts -> Product (List.map sub parts)
    | Case c -> Case { c with constructor = constructor change c.constructor; parts = List.map sub c.parts } in
  { p with shape; pattern_type = ty change p.pattern_type }

let case change c = { c with pattern = pattern change c.pattern }

let rec expression change e =
  let e = map_children (expression change) e in
  let term =
    match e.term with
    | Lambda (p, body) -> Lambda (pattern change p, body)
    | Cases cases -> Cases (List.map (case change) cases)
    | Let (p, value, body) -> Let (pattern change p, value, body)
    | Match (subject, cases) -> Match (subject, List.map (case change) cases)
    | Make (c, args) -> Make (constructor change c, args)
    | Record r -> Record { r with record = constructor change r.record }
    | Field f -> Field { f with record = constructor change f.record }
    | Primitive p -> Primitive { p with family = Option.map change p.family }
    | Traverse t ->
      let operation = match t.operation with
        | Fold f -> Fold { f with accumulator = pattern change f.accumulator }
        | (Tabulate | Fill _ | Search _ | Parallel _) as o -> o in
      Traverse { t with index = pattern change t.index; operation }
    | term -> term in
  { e with term; ty = ty change e.ty }

let declaration change = function
  | Data_type d ->
    let variant v = { v with fields = List.map (ty change) v.fields } in
    Data_type { d with data_name = change d.data_name; variants = List.map variant d.variants }
  | Function_def f ->
    let body = match map_body (expression change) f.body with
      | Function_cases cases -> Function_cases (List.map (case change) cases)
      | body -> body in
    Function_def { f with body; inputs = List.map (ty change) f.inputs; output = ty change f.output;
                   params = List.map (pattern change) f.params }

(* The new names of the types that need one, and none for a type that keeps its own. *)
let shared declarations =
  let functions = List.map (fun f -> f.name) (functions declarations) and types = data_types declarations in
  let tags = List.concat_map (fun d -> List.map (fun v -> v.variant) d.variants) types in
  let taken = functions @ tags @ List.map (fun d -> d.data_name) types in
  let rec free name = if List.mem name taken then free (name ^ "_type") else name in
  let rename d = if List.mem d.data_name functions then Some (d.data_name, free d.data_name) else None in
  List.filter_map rename types
