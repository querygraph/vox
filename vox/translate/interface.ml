(* The declarations of a module as its signature shows them, with every contract resolved. *)
open Program

let same_shape a b =
  match a, b with
  | Function_def a, Function_def b ->
    a.arity = b.arity && a.inputs = b.inputs && a.output = b.output && a.labels = b.labels
  | Data_type a, Data_type b ->
    let labels d = Option.fold ~none:[] ~some:(List.map (fun l -> l.label)) d.record in
    let variants d = List.map (fun v -> v.variant, v.fields) d.variants in
    a.data_arity = b.data_arity && labels a = labels b && variants a = variants b
  | _ -> false

let key = function Function_def f -> `Function, f.name | Data_type d -> `Data, d.data_name
let place = function Function_def f -> f.span | Data_type d -> d.data_span
let name d = snd (key d)

(* The signature must state every contract, so that a caller can see it. An induction
   invariant may stay private, because it never narrows what a caller may pass. *)
let public_rules ~file ~interface f spec =
  let merge (kind, label) =
    match rule kind f, rule kind spec with
    | Some mine, stated when kind <> Invariant || stated <> None ->
      (match stated with
       | Some rule when rule.predicate = mine.predicate -> Some (kind, { rule with rule_file = Some interface })
       | _ ->
         Issue.contract ~file mine.rule_span "declare the same [@@vox.%s %s] in %s" label mine.predicate interface)
    | mine, None -> Option.map (fun rule -> kind, rule) mine
    | _, Some rule -> Some (kind, { rule with rule_file = Some interface })
  in
  List.filter_map merge rule_kinds

let visible ~file (report : Decode.report) =
  let interface = Filename.remove_extension file ^ ".mli" in
  match report.signature with
  | None -> report.declarations
  | Some { declarations = specs; _ } ->
    let public = Hashtbl.create 16 in
    let publish spec =
      if Hashtbl.mem public (key spec) then
        Issue.unsupported ~file:interface (place spec) "duplicate declaration";
      Hashtbl.add public (key spec) spec in
    List.iter publish specs;
    let show d =
      match d, Hashtbl.find_opt public (key d) with
      | Function_def { check = Some (_, span); _ }, None ->
        Issue.unsupported ~file span "export a property in the signature before requesting a check"
      | Function_def f, None -> Function_def { f with public = false }
      | Data_type d, None -> Data_type { d with data_public = false }
      | _, Some spec ->
        Hashtbl.remove public (key d);
        if not (same_shape spec d) then
          Issue.unsupported ~file:interface (place spec)
            "expected the full implementation type of %s without specialization" (name d);
        match d, spec with
        | Function_def f, Function_def spec ->
          let check = match spec.check with Some (_, span) -> Some (Some interface, span) | None -> f.check in
          Function_def { f with rules = public_rules ~file ~interface f spec; check }
        | _ -> d
    in
    let result = List.map show report.declarations in
    match List.find_opt (fun spec -> Hashtbl.mem public (key spec)) specs with
    | None -> result
    | Some spec when report.selected ->
      Issue.unsupported ~file:interface (place spec) "include %s in the selection before exporting it" (name spec)
    | Some _ -> failwith "signature declaration without an implementation"

(* Contracts *)

let rec display = function
  | Param i when i < 26 -> Printf.sprintf "'%c" (Char.chr (Char.code 'a' + i))
  | Param i -> Printf.sprintf "'a%d" i
  | Data (name, []) -> name
  | Data (name, [ arg ]) -> display arg ^ " " ^ name
  | Data (name, args) -> "(" ^ String.concat ", " (List.map display args) ^ ") " ^ name
  | Tuple parts -> "(" ^ String.concat " * " (List.map display parts) ^ ")"
  | Arrow parts -> "(" ^ String.concat " -> " (List.map display parts) ^ ")"
  | Capability name -> name

let signature inputs output = String.concat " -> " (List.map display (inputs @ [ output ]))

(* The place of the array whose length a traversal uses. *)
let measured f =
  match traversal f with
  | Some { length = { term = Primitive { name = "Iarray.length"; args = { term = Var slot; _ } :: _; _ }; _ }; _ } ->
    List.find_index (fun p -> match p.shape with Bind b -> b.slot = slot | _ -> false) f.params
  | _ -> None

let same_length ~fail f other =
  match measured f, measured other with
  | Some own, Some place -> if own <> place then fail "Use the same input array for both lengths."
  | _ -> fail "Use the length of an immutable array parameter."

let name_of kind f = Option.map (fun r -> r.predicate) (rule kind f)

(* [f] promises the same results as a simpler traversal. *)
let reference ~fail f other =
  let simple = match traversal other with Some { operation = Tabulate | Fill { ranges = None; _ }; _ } -> true | _ -> false in
  let array = match traversal f with Some { operation = Tabulate | Fill _ | Parallel _; _ } -> true | _ -> false in
  if not (array && simple) then
    fail "Use [@@vox.same_as f] on an Iarray traversal, Parallel.init or a private fill. \
          Define f first with a direct traversal or a private fill.";
  if rule Ensures_each f <> None || rule Ensures f <> None then fail "State the result predicate on the direct reference.";
  if f.inputs <> other.inputs || f.output <> other.output then
    fail "Both functions must accept the same data and return the same type.";
  (match Fragment.element f.output with
   | Data (("int" | "bool"), []) | Data ("option", [ Data (("int" | "bool"), []) ]) -> ()
   | _ -> fail "Compare arrays of integers, Booleans or options of either.");
  if name_of Requires f <> name_of Requires other then fail "Use the same precondition on both functions.";
  same_length ~fail f other

(* A predicate for machine code may be more general than the function. It can ignore an
   argument, or need only the length of an array. *)
let resolve ~file ~machine f earlier =
  let operation = Option.map (fun t -> t.operation) (traversal f) in
  let array = match operation with Some (Tabulate | Fill _ | Parallel _) -> true | _ -> false in
  let resolve (kind, rule) =
    let label = List.assoc kind rule_kinds in
    let where = Option.value rule.rule_file ~default:file in
    let fail why = Issue.contract ~file:where rule.rule_span "%s %s %s. %s" f.name label rule.predicate why in
    let use = Printf.sprintf "Use [@@vox.%s p] %s" in
    (match kind, operation with
     | (Invariant | Step), Some (Fold _) -> ()
     | (Invariant | Step), _ -> fail (use label "on a left fold or a private counter loop.")
     | _, Some (Search s) when kind <> Requires && kind <> Search.criterion s ->
       fail (use (List.assoc (Search.criterion s) rule_kinds) "for the search condition.")
     | (First | Test), Some (Search _) -> ()
     | (First | Test), _ -> fail (use label "on a standard immutable array search.")
     | Ensures_each, _ when not (array && Fragment.array f.output) ->
       fail "Use [@@vox.ensures_each] on a Parallel.init worker or an Iarray traversal."
     | Ensures, _ when Fragment.array f.output ->
       fail "Use [@@vox.ensures_each p] to check each result of an array traversal."
     | _ -> ());
    if not (List.mem kind [ Requires; Invariant; Step ]) && f.check <> None then fail "Use one result predicate or [@@vox.check].";
    let called = if kind = Same_as then "reference" else "predicate" in
    let predicate =
      match List.find_opt (fun p -> p.name = rule.predicate) earlier with
      | Some predicate -> predicate
      | None -> fail (Printf.sprintf "Define the %s earlier in the implementation." called) in
    let private_ = kind = Invariant && where = file in
    if f.public && not predicate.public && not private_ then
      fail (Printf.sprintf "Export the %s in the signature." called);
    let rule = { rule with rule_file = Some where } in
    if kind = Same_as then begin reference ~fail f predicate; kind, rule end
    else begin
      if predicate.rules <> [] then fail "The predicate needs an unconditional definition.";
      let universal =
        match traversal predicate with
        | Some { operation = Search s; _ } ->
          if kind <> Requires || s <> All || not array then
            fail "Use Iarray.for_all as the precondition of an array worker.";
          if predicate.inputs <> f.inputs || predicate.output <> bool then
            fail "A universal check takes the same arguments and returns a Boolean.";
          same_length ~fail f predicate;
          true
        | _ -> false in
      let extra, suffix =
        match kind with
        | Ensures -> [ f.output ], " followed by the result"
        | First | Test -> [ int ], " followed by the position to test"
        | Step -> [ int; f.output; f.output ], " followed by the position, old accumulator and new accumulator"
        | Invariant -> [ int; f.output ], " followed by the visited count and accumulator"
        | Ensures_each -> [ int; Fragment.element f.output ], " followed by the position and one result"
        | Requires | Same_as -> [], "" in
      let expected = f.inputs @ extra in
      let general = predicate.inputs <> expected || predicate.output <> bool in
      let admissible t = not (Fragment.exists_type (function Arrow _ | Capability _ -> true | _ -> false) t) in
      let types = if general then Instance.arguments ~admissible predicate expected bool else None in
      if general && types = None then
        fail (Printf.sprintf "Expected the same arguments%s and a Boolean answer. %s has type %s. This use needs %s."
          suffix rule.predicate (signature predicate.inputs predicate.output) (signature expected bool));
      kind, { rule with types; universal }
    end in
  { f with rules = List.map resolve f.rules }

let bind ~file ~machine declarations =
  let bind (earlier, result) = function
    | Data_type _ as d -> earlier, d :: result
    | Function_def f -> let f = resolve ~file ~machine f earlier in f :: earlier, Function_def f :: result in
  List.rev (snd (List.fold_left bind ([], []) declarations))
