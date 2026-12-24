(* A function on a record often reads the fields one by one:

     let rec flip x = { left = flip x.left; right = flip x.right }

   AnTT only sees that a field is smaller if a pattern shows it. So this becomes
   [match x with { left; right } -> ...]. *)
open Program

(* The pattern that shows the fields of the record in [slot], and [body] with its variables instead.
   Their numbers follow all those in [patterns] and [body]. *)
let show patterns slot ty record width body =
  let used = List.concat_map inside (patterns @ List.concat_map bound (within body)) in
  let first = 1 + List.fold_left (fun n p -> match p.shape with Bind b -> max n b.slot | _ -> n) (-1) used in
  let read (e : expr) = match e.term with Field { base = { term = Var s; _ }; index; _ } when s = slot -> Some index | _ -> None in
  let part i =
    match List.find_opt (fun e -> read e = Some i) (within body) with
    | Some e -> { shape = Bind { slot = first + i; name = "field" }; pattern_type = e.ty; pattern_span = e.span }
    | None -> { shape = Omitted; pattern_type = Tuple []; pattern_span = body.span } in
  let rec replace (e : expr) = match read e with Some i -> { e with term = Var (first + i) } | None -> map_children replace e in
  { shape = Case { constructor = record; parts = List.init width part; width = Some width }; pattern_type = ty; pattern_span = body.span },
  replace body

(* Only for a recursive function that doesn't match on an argument itself. *)
let func f =
  let argument slot = List.exists (fun p -> match p.shape with Bind b -> b.slot = slot | _ -> false) f.params in
  let field (e : expr) = match e.term with
    | Field { base = { term = Var slot; _ } as x; record; width; _ } when argument slot -> Some (slot, x, record, width)
    | _ -> None in
  match f.body with
  | Expression { term = Match ({ term = Var slot; _ }, _); _ } when argument slot -> f
  | Expression e when f.recursive ->
    (match List.find_map field (within e) with
     | None -> f
     | Some (slot, x, record, width) ->
       let pattern, body = show f.params slot x.ty record width e in
       { f with body = Expression { e with term = Match (x, [ { pattern; guard = None; admitted = None; body } ]) } })
  | _ -> f

(* A record that contains itself, as [{ value : int; kids : tree list }] does, becomes a type with
   one constructor. A proof by cases can then follow its parts, as it does for any other tree. *)

let recursive declarations =
  let blocks = List.filter Layouts.inside_out (Nested.blocks (data_types declarations)) in
  List.filter (fun d -> d.record <> None) (List.concat blocks)

let constructed records f =
  let next = ref (unused_slot f) in
  let known ty = match ty with Data (name, args) -> Option.map (fun d -> d, args) (List.find_opt (fun d -> d.data_name = name) records) | _ -> None in
  let types (d, args) = List.map (Instance.apply args) (List.hd d.variants).fields in
  (* Match on the record, and give [body] its fields. *)
  let match_ found (record : expr) constructor ~wanted body =
    let part i ty =
      if not (wanted i) then { shape = Any; pattern_type = ty; pattern_span = record.span }, None
      else begin
        let slot = !next in
        incr next;
        { shape = Bind { slot; name = "field" }; pattern_type = ty; pattern_span = record.span }, Some { term = Var slot; ty; span = record.span }
      end in
    let parts, values = List.split (List.mapi part (types found)) in
    let pattern = { shape = Case { constructor; parts; width = None }; pattern_type = record.ty; pattern_span = record.span } in
    Match (record, [ { pattern; guard = None; admitted = None; body = body values } ]) in
  let rec pattern p =
    let shape = match p.shape with
      | (Any | Omitted | Bind _) as s -> s
      | Alias (a, b) -> Alias (pattern a, pattern b)
      | Or (a, b) -> Or (pattern a, pattern b)
      | Product parts -> Product (List.map pattern parts)
      | Case c -> Case { c with parts = List.map pattern c.parts; width = if known p.pattern_type = None then c.width else None } in
    { p with shape } in
  let case c = { c with pattern = pattern c.pattern } in
  let rec expression old =
    let e = map_children expression old in
    let term = match e.term with
      | Field { base; index; record; _ } when known base.ty <> None ->
        match_ (Option.get (known base.ty)) base record ~wanted:(( = ) index) (fun values -> Option.get (List.nth values index))
      | Record { base; fields; record; _ } when known e.ty <> None ->
        let make values = Make (record, List.map2 (fun kept value -> Option.get (if value = None then kept else value)) values fields) in
        (match base with
         | None -> make (List.map (fun _ -> None) fields)
         | Some base ->
           match_ (Option.get (known e.ty)) base record ~wanted:(fun i -> List.nth fields i = None) (fun values -> { e with term = make values }))
      | Lambda (p, body) -> Lambda (pattern p, body)
      | Cases cases -> Cases (List.map case cases)
      | Let (p, value, body) -> Let (pattern p, value, body)
      | Match (subject, cases) -> Match (subject, List.map case cases)
      | term -> term in
    { e with term } in
  let body = match map_body expression f.body with
    | Function_cases cases -> Function_cases (List.map case cases)
    | body -> body in
  { f with body; params = List.map pattern f.params }

(* The declarations without such records. *)
let declarations ~file all =
  match recursive all with
  | [] -> all
  | records ->
    Fields.check ~file all;
    let change = function
      | Data_type d when List.memq d records -> Data_type { d with record = None }
      | Data_type _ as d -> d
      | Function_def f -> Function_def (constructed records (func f)) in
    List.map change all
