(* Change the names in a declaration, wherever they occur. *)
open Program

type t = {
  family : string -> string;  (* A type. *)
  constructor : constructor -> constructor;
  func : string -> string;  (* A function of the module. *)
  import : (string -> string -> string) option;  (* A function of another module, once it is a part of this one. *)
  uid : constructor -> int -> string -> string;  (* The identifier of a field. *)
  place : span -> span;
}

let types family =
  { family; constructor = (fun c -> { c with family = family c.family }); func = Fun.id;
    import = None; uid = (fun _ _ uid -> uid); place = Fun.id }

let rec ty r = function
  | Param _ | Capability _ as t -> t
  | Data (name, args) -> Data (r.family name, List.map (ty r) args)
  | Arrow parts -> Arrow (List.map (ty r) parts)
  | Tuple parts -> Tuple (List.map (ty r) parts)

let rec pattern r p =
  let sub = pattern r in
  let shape =
    match p.shape with
    | (Any | Omitted | Bind _) as s -> s
    | Alias (a, b) -> Alias (sub a, sub b)
    | Or (a, b) -> Or (sub a, sub b)
    | Product parts -> Product (List.map sub parts)
    | Case c -> Case { c with constructor = r.constructor c.constructor; parts = List.map sub c.parts } in
  { shape; pattern_type = ty r p.pattern_type; pattern_span = r.place p.pattern_span }

let case r c = { c with pattern = pattern r c.pattern }

let rec expression r e =
  let e = map_children (expression r) e in
  let term =
    match e.term with
    | Lambda (p, body) -> Lambda (pattern r p, body)
    | Cases cases -> Cases (List.map (case r) cases)
    | Let (p, value, body) -> Let (pattern r p, value, body)
    | Match (subject, cases) -> Match (subject, List.map (case r) cases)
    | Make (c, args) -> Make (r.constructor c, args)
    | Record o -> Record { o with record = r.constructor o.record }
    | Field f -> Field { f with record = r.constructor f.record; uid = r.uid f.record f.index f.uid }
    | Import { unit_name; name; args; _ } when r.import <> None -> Call ((Option.get r.import) unit_name name, args)
    | Primitive p -> Primitive { p with family = Option.map r.family p.family }
    | Assert a -> Assert { a with check = r.place a.check }
    | Unreachable u -> Unreachable { u with check = r.place u.check }
    | Call (name, args) -> Call (r.func name, args)
    | Function name -> Function (r.func name)
    | Traverse t ->
      let operation = match t.operation with
        | Fold f -> Fold { f with accumulator = pattern r f.accumulator }
        | (Tabulate | Fill _ | Search _ | Parallel _) as o -> o in
      Traverse { t with index = pattern r t.index; operation }
    | term -> term in
  { term; ty = ty r e.ty; span = r.place e.span }

let rule r (kind, (rule : rule)) =
  kind, { rule with predicate = r.func rule.predicate; rule_span = r.place rule.rule_span }

let declaration r = function
  | Data_type d ->
    let tag variant = (r.constructor { family = d.data_name; tag = variant }).tag in
    let variant v =
      { variant = tag v.variant; fields = List.map (ty r) v.fields; variant_span = r.place v.variant_span } in
    Data_type { d with data_name = r.family d.data_name; variants = List.map variant d.variants;
                       data_span = r.place d.data_span }
  | Function_def f ->
    let body = match map_body (expression r) f.body with
      | Function_cases cases -> Function_cases (List.map (case r) cases)
      | body -> body in
    Function_def { f with name = r.func f.name; body; inputs = List.map (ty r) f.inputs; output = ty r f.output;
                   params = List.map (pattern r) f.params; rules = List.map (rule r) f.rules; span = r.place f.span }
