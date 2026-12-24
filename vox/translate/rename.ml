(* Change the names in a declaration, wherever they occur. *)
open Program

type t = {
  family : string -> string;  (* The name of a type. *)
  ty : ty -> ty;
  constructor : ty -> constructor -> constructor;  (* Given the type of the value, before the change. *)
  tuple : ty -> constructor option;  (* For a tuple that becomes a type with a constructor. *)
  func : string -> string;  (* A function of the module. *)
  import : (string -> string -> string) option;  (* A function of another module, once it is a part of this one. *)
  uid : constructor -> int -> string -> string;  (* The identifier of a field. *)
  place : span -> span;
  variable : binder -> binder;  (* Where a variable gets its value. A use of it has no name. *)
}

(* Change only the names in a type. *)
let rec named family = function
  | Param _ | Capability _ as t -> t
  | Data (name, args) -> Data (family name, List.map (named family) args)
  | Arrow parts -> Arrow (List.map (named family) parts)
  | Tuple parts -> Tuple (List.map (named family) parts)

let nothing =
  { family = Fun.id; ty = Fun.id; constructor = (fun _ c -> c); tuple = (fun _ -> None); func = Fun.id;
    import = None; uid = (fun _ _ uid -> uid); place = Fun.id; variable = Fun.id }

let types family = { nothing with family; ty = named family; constructor = (fun _ c -> { c with family = family c.family }) }

let rec pattern r p =
  let sub = pattern r in
  let shape =
    match p.shape with
    | (Any | Omitted) as s -> s
    | Bind b -> Bind (r.variable b)
    | Alias (a, b) -> Alias (sub a, sub b)
    | Or (a, b) -> Or (sub a, sub b)
    | Product parts ->
      let parts = List.map sub parts in
      (match r.tuple p.pattern_type with Some constructor -> Case { constructor; parts; width = None } | None -> Product parts)
    | Case c -> Case { c with constructor = r.constructor p.pattern_type c.constructor; parts = List.map sub c.parts } in
  { shape; pattern_type = r.ty p.pattern_type; pattern_span = r.place p.pattern_span }

let case r c = { c with pattern = pattern r c.pattern }

let rec expression r (old : expr) =
  let e = map_children (expression r) old in
  let term =
    match e.term with
    | Lambda (p, body) -> Lambda (pattern r p, body)
    | Cases cases -> Cases (List.map (case r) cases)
    | Let (p, value, body) -> Let (pattern r p, value, body)
    | Match (subject, cases) -> Match (subject, List.map (case r) cases)
    | Make (c, args) -> Make (r.constructor old.ty c, args)
    | Pair args -> (match r.tuple old.ty with Some constructor -> Make (constructor, args) | None -> Pair args)
    | Record o -> Record { o with record = r.constructor old.ty o.record }
    | Field f ->
      let whole = match old.term with Field { base; _ } -> base.ty | _ -> assert false in
      Field { f with record = r.constructor whole f.record; uid = r.uid f.record f.index f.uid }
    | Import { unit_name; name; args; _ } when r.import <> None -> Call ((Option.get r.import) unit_name name, args)
    | Primitive p -> Primitive { p with family = Option.map r.family p.family }
    | Assert a -> Assert { a with check = r.place a.check }
    | Unreachable u -> Unreachable { u with check = r.place u.check }
    | Call (name, args) -> Call (r.func name, args)
    | Function name -> Function (r.func name)
    | Var slot -> Var (r.variable { slot; name = "" }).slot
    | Apply (slot, args) -> Apply ((r.variable { slot; name = "" }).slot, args)
    | Traverse t ->
      let operation = match t.operation with
        | Fold f -> Fold { f with accumulator = pattern r f.accumulator }
        | (Tabulate | Fill _ | Search _ | Parallel _) as o -> o in
      Traverse { t with index = pattern r t.index; operation }
    | term -> term in
  { term; ty = r.ty e.ty; span = r.place e.span }

let rule r (kind, (rule : rule)) =
  kind, { rule with predicate = r.func rule.predicate; types = Option.map (List.map r.ty) rule.types; rule_span = r.place rule.rule_span }

let rec func r f =
  let body = match map_body (expression r) f.body with
    | Function_cases cases -> Function_cases (List.map (case r) cases)
    | body -> body in
  { f with name = r.func f.name; body; inputs = List.map r.ty f.inputs; output = r.ty f.output;
           params = List.map (pattern r) f.params; rules = List.map (rule r) f.rules; span = r.place f.span;
           gate = Option.map (func r) f.gate }

let declaration r = function
  | Data_type d ->
    let tag variant = (r.constructor (Data (d.data_name, [])) { family = d.data_name; tag = variant }).tag in
    let variant v =
      { variant = tag v.variant; fields = List.map r.ty v.fields; variant_span = r.place v.variant_span } in
    Data_type { d with data_name = r.family d.data_name; variants = List.map variant d.variants;
                       data_span = r.place d.data_span }
  | Function_def f -> Function_def (func r f)
