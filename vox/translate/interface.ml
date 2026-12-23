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

(* The contracts of a function without a traversal: a condition on the arguments and one on
   the result. A predicate for machine code may be more general than the function. It can
   ignore an argument, or need only the length of an array. *)
let resolve ~file ~machine f earlier =
  let resolve (kind, rule) =
    let label = List.assoc kind rule_kinds in
    let where = Option.value rule.rule_file ~default:file in
    let fail format =
      Printf.ksprintf
        (fun why -> Issue.contract ~file:where rule.rule_span "%s %s %s. %s" f.name label rule.predicate why) format in
    (match kind with
     | Invariant | Step -> fail "Use [@@vox.%s p] on a left fold or a private counter loop." label
     | First | Test -> fail "Use [@@vox.%s p] on a standard immutable array search." label
     | Ensures_each -> fail "Use [@@vox.ensures_each] on a Parallel.init worker or an Iarray traversal."
     | Requires | Ensures | Same_as -> ());
    if kind = Ensures && Fragment.array f.output then
      fail "Use [@@vox.ensures_each p] to check each result of an array traversal.";
    if kind <> Requires && f.check <> None then fail "Use one result predicate or [@@vox.check].";
    let predicate =
      match List.find_opt (fun p -> p.name = rule.predicate) earlier with
      | Some predicate -> predicate
      | None ->
        fail "Define the %s earlier in the implementation." (if kind = Same_as then "reference" else "predicate") in
    if f.public && not predicate.public then
      fail "Export the %s in the signature." (if kind = Same_as then "reference" else "predicate");
    let application inputs =
      let admissible t = Fragment.value (Fragment.element t) in
      if machine then Instance.arguments ~admissible predicate inputs bool else None in
    if kind = Same_as then
      fail "Use [@@vox.same_as f] on an Iarray traversal, Parallel.init or a private fill. \
            Define f first with a direct traversal or a private fill.";
    if predicate.rules <> [] then fail "The predicate needs an unconditional definition.";
    let expected, suffix =
      if kind = Ensures then f.inputs @ [ f.output ], " followed by the result" else f.inputs, "" in
    let general = predicate.inputs <> expected || predicate.output <> bool in
    let types = if general then application expected else None in
    if general && types = None then
      fail "Expected the same arguments%s and a Boolean answer. %s has type %s. This use needs %s."
        suffix rule.predicate (signature predicate.inputs predicate.output) (signature expected bool);
    kind, { rule with rule_file = Some where; types }
  in
  { f with rules = List.map resolve f.rules }

let bind ~file ~machine declarations =
  let bind (earlier, result) = function
    | Data_type _ as d -> earlier, d :: result
    | Function_def f -> let f = resolve ~file ~machine f earlier in f :: earlier, Function_def f :: result in
  List.rev (snd (List.fold_left bind ([], []) declarations))
