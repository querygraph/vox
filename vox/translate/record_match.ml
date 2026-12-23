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
